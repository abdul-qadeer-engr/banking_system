-- Audit Logging System for Secure Banking Application
-- Run this after secure_banking_schema.sql
-- Target: PostgreSQL

BEGIN;

-- 1) Schema additions for login attempt logging
CREATE TABLE IF NOT EXISTS login_attempts (
    attempt_id           BIGSERIAL PRIMARY KEY,
    user_id              BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    username             VARCHAR(60) NOT NULL,
    is_success           BOOLEAN NOT NULL,
    failure_reason       VARCHAR(200),
    ip_address           INET NOT NULL,
    user_agent           VARCHAR(300),
    attempted_at         TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_login_attempts_user_id
    ON login_attempts(user_id);

CREATE INDEX IF NOT EXISTS idx_login_attempts_attempted_at
    ON login_attempts(attempted_at);

CREATE INDEX IF NOT EXISTS idx_audit_logs_action_created
    ON audit_logs(action, created_at);


-- 2) Trigger function: login attempts -> audit_logs
CREATE OR REPLACE FUNCTION fn_audit_login_attempt()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO public
AS $$
BEGIN
    INSERT INTO audit_logs (
        actor_user_id,
        action,
        entity_name,
        entity_pk,
        operation_result,
        reason,
        ip_address,
        user_agent,
        created_at,
        new_data
    )
    VALUES (
        NEW.user_id,
        'LOGIN_ATTEMPT',
        'login_attempts',
        NEW.attempt_id::text,
        CASE WHEN NEW.is_success THEN 'success' ELSE 'failed' END,
        NEW.failure_reason,
        NEW.ip_address,
        NEW.user_agent,
        NEW.attempted_at,
        jsonb_build_object(
            'username', NEW.username,
            'is_success', NEW.is_success
        )
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_login_attempt ON login_attempts;
CREATE TRIGGER trg_audit_login_attempt
AFTER INSERT ON login_attempts
FOR EACH ROW
EXECUTE FUNCTION fn_audit_login_attempt();


-- 3) Trigger function: transactions -> audit_logs
CREATE OR REPLACE FUNCTION fn_audit_transaction_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO public
AS $$
DECLARE
    v_actor_user_id BIGINT;
    v_ip INET;
    v_ip_text TEXT;
BEGIN
    -- Optional app-level context, set by backend per request:
    -- SET LOCAL app.current_user_id = '123';
    -- SET LOCAL app.client_ip = '203.0.113.10';
    v_actor_user_id := NULLIF(current_setting('app.current_user_id', true), '')::BIGINT;
    v_ip_text := NULLIF(current_setting('app.client_ip', true), '');

    IF v_ip_text IS NOT NULL THEN
        v_ip := v_ip_text::INET;
    END IF;

    IF TG_OP = 'INSERT' THEN
        INSERT INTO audit_logs (
            actor_user_id,
            action,
            entity_name,
            entity_pk,
            operation_result,
            ip_address,
            created_at,
            new_data
        ) VALUES (
            COALESCE(v_actor_user_id, NEW.initiated_by_user_id),
            'TRANSACTION_CREATED',
            'transactions',
            NEW.transaction_id::text,
            'success',
            v_ip,
            NOW(),
            to_jsonb(NEW)
        );
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO audit_logs (
            actor_user_id,
            action,
            entity_name,
            entity_pk,
            operation_result,
            reason,
            ip_address,
            created_at,
            old_data,
            new_data
        ) VALUES (
            COALESCE(v_actor_user_id, NEW.initiated_by_user_id, OLD.initiated_by_user_id),
            'TRANSACTION_UPDATED',
            'transactions',
            NEW.transaction_id::text,
            'success',
            CASE
                WHEN OLD.status IS DISTINCT FROM NEW.status THEN
                    'Status changed from ' || OLD.status || ' to ' || NEW.status
                ELSE
                    'Transaction row updated'
            END,
            v_ip,
            NOW(),
            to_jsonb(OLD),
            to_jsonb(NEW)
        );
        RETURN NEW;
    END IF;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_transaction_change ON transactions;
CREATE TRIGGER trg_audit_transaction_change
AFTER INSERT OR UPDATE ON transactions
FOR EACH ROW
EXECUTE FUNCTION fn_audit_transaction_change();


-- 4) Trigger function: account updates -> audit_logs
CREATE OR REPLACE FUNCTION fn_audit_account_update()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO public
AS $$
DECLARE
    v_actor_user_id BIGINT;
    v_ip INET;
    v_ip_text TEXT;
BEGIN
    v_actor_user_id := NULLIF(current_setting('app.current_user_id', true), '')::BIGINT;
    v_ip_text := NULLIF(current_setting('app.client_ip', true), '');

    IF v_ip_text IS NOT NULL THEN
        v_ip := v_ip_text::INET;
    END IF;

    INSERT INTO audit_logs (
        actor_user_id,
        action,
        entity_name,
        entity_pk,
        operation_result,
        ip_address,
        created_at,
        old_data,
        new_data
    ) VALUES (
        v_actor_user_id,
        'ACCOUNT_UPDATED',
        'accounts',
        NEW.account_id::text,
        'success',
        v_ip,
        NOW(),
        to_jsonb(OLD),
        to_jsonb(NEW)
    );

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_audit_account_update ON accounts;
CREATE TRIGGER trg_audit_account_update
AFTER UPDATE ON accounts
FOR EACH ROW
EXECUTE FUNCTION fn_audit_account_update();

COMMIT;


-- 5) Sample logging queries
-- Sample login attempts (fires login audit trigger)
INSERT INTO login_attempts (user_id, username, is_success, failure_reason, ip_address, user_agent)
VALUES
    (1, 'owner.admin', TRUE, NULL, '203.0.113.10', 'Mozilla/5.0 Demo Browser'),
    (NULL, 'unknown.user', FALSE, 'Invalid username/password', '203.0.113.11', 'Mozilla/5.0 Demo Browser');

-- Sample account update audit (fires account update trigger)
-- Replace account_id as needed for your data.
UPDATE accounts
SET status = 'frozen', updated_at = NOW()
WHERE account_id = 1;

-- Sample transaction audit (fires transaction insert/update triggers)
-- Replace account IDs as needed for your data.
INSERT INTO transactions (
    txn_reference,
    account_id,
    counterparty_account_id,
    initiated_by_user_id,
    txn_type,
    amount,
    currency_code,
    status,
    description,
    transaction_date,
    value_date
)
VALUES (
    'TXN-AUDIT-DEMO-0001',
    1,
    2,
    1,
    'transfer',
    25000.00,
    'PKR',
    'pending',
    'Audit demo transfer',
    NOW(),
    CURRENT_DATE
)
ON CONFLICT (txn_reference) DO NOTHING;

UPDATE transactions
SET status = 'posted'
WHERE txn_reference = 'TXN-AUDIT-DEMO-0001';

-- 6) Read sample logs
SELECT
    audit_id,
    actor_user_id,
    action,
    entity_name,
    entity_pk,
    operation_result,
    ip_address,
    created_at
FROM audit_logs
WHERE action IN ('LOGIN_ATTEMPT', 'TRANSACTION_CREATED', 'TRANSACTION_UPDATED', 'ACCOUNT_UPDATED')
ORDER BY audit_id DESC
LIMIT 20;
