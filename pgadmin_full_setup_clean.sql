-- Clean pgAdmin setup script (no demo/example executions)
-- Generated: 2026-03-29 18:19:38


-- =====================================================
-- BEGIN FILE: secure_banking_schema.sql
-- =====================================================

-- Secure Banking Database Schema (3NF)
-- Generated: 2026-03-29
-- Target: PostgreSQL

BEGIN;

CREATE TABLE roles (
    role_id              SMALLSERIAL PRIMARY KEY,
    role_name            VARCHAR(40) NOT NULL UNIQUE,
    description          VARCHAR(200),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_roles_allowed
        CHECK (role_name IN ('Owner', 'Manager', 'Finance Director', 'Staff', 'Cashier', 'Customer'))
);

CREATE TABLE permissions (
    permission_id        SMALLSERIAL PRIMARY KEY,
    permission_code      VARCHAR(60) NOT NULL UNIQUE,
    permission_name      VARCHAR(100) NOT NULL,
    description          VARCHAR(250),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_permission_code
        CHECK (
            permission_code IN (
                'view_accounts',
                'transfer_funds',
                'approve_transactions',
                'view_fraud_alerts'
            )
        )
);

CREATE TABLE role_permissions (
    role_id              SMALLINT NOT NULL REFERENCES roles(role_id) ON DELETE CASCADE,
    permission_id        SMALLINT NOT NULL REFERENCES permissions(permission_id) ON DELETE CASCADE,
    granted_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    granted_by_user_id   BIGINT,
    PRIMARY KEY (role_id, permission_id)
);

CREATE TABLE users (
    user_id              BIGSERIAL PRIMARY KEY,
    role_id              SMALLINT NOT NULL REFERENCES roles(role_id) ON DELETE RESTRICT,
    username             VARCHAR(60) NOT NULL UNIQUE,
    email                VARCHAR(150) NOT NULL UNIQUE,
    password_hash        TEXT NOT NULL,
    status               VARCHAR(20) NOT NULL DEFAULT 'active',
    mfa_enabled          BOOLEAN NOT NULL DEFAULT FALSE,
    last_login_at        TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_user_status
        CHECK (status IN ('active', 'locked', 'disabled'))
);

ALTER TABLE role_permissions
    ADD CONSTRAINT fk_role_permissions_granted_by
    FOREIGN KEY (granted_by_user_id)
    REFERENCES users(user_id)
    ON DELETE SET NULL;

CREATE TABLE customers (
    customer_id          BIGSERIAL PRIMARY KEY,
    customer_number      VARCHAR(30) NOT NULL UNIQUE,
    user_id              BIGINT UNIQUE REFERENCES users(user_id) ON DELETE SET NULL,
    first_name           VARCHAR(80) NOT NULL,
    last_name            VARCHAR(80) NOT NULL,
    date_of_birth        DATE NOT NULL,
    national_id          VARCHAR(50) NOT NULL UNIQUE,
    phone                VARCHAR(30) NOT NULL,
    email                VARCHAR(150) UNIQUE,
    kyc_status           VARCHAR(20) NOT NULL DEFAULT 'pending',
    risk_profile_score   NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    is_pep               BOOLEAN NOT NULL DEFAULT FALSE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_kyc_status
        CHECK (kyc_status IN ('pending', 'verified', 'rejected')),
    CONSTRAINT chk_customer_risk_score
        CHECK (risk_profile_score >= 0 AND risk_profile_score <= 100)
);

CREATE TABLE accounts (
    account_id           BIGSERIAL PRIMARY KEY,
    account_number       VARCHAR(34) NOT NULL UNIQUE,
    iban                 VARCHAR(34) UNIQUE,
    customer_id          BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    account_type         VARCHAR(20) NOT NULL,
    currency_code        CHAR(3) NOT NULL,
    balance              NUMERIC(18,2) NOT NULL DEFAULT 0.00,
    status               VARCHAR(20) NOT NULL DEFAULT 'active',
    opened_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    closed_at            TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_account_type
        CHECK (account_type IN ('savings', 'current', 'business', 'loan')),
    CONSTRAINT chk_account_status
        CHECK (status IN ('active', 'frozen', 'closed')),
    CONSTRAINT chk_account_balance_non_negative
        CHECK (balance >= 0),
    CONSTRAINT chk_account_closed_after_opened
        CHECK (closed_at IS NULL OR closed_at >= opened_at)
);

CREATE TABLE transactions (
    transaction_id       BIGSERIAL PRIMARY KEY,
    txn_reference        VARCHAR(40) NOT NULL UNIQUE,
    account_id           BIGINT NOT NULL REFERENCES accounts(account_id) ON DELETE RESTRICT,
    counterparty_account_id BIGINT REFERENCES accounts(account_id) ON DELETE SET NULL,
    initiated_by_user_id BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    txn_type             VARCHAR(20) NOT NULL,
    amount               NUMERIC(18,2) NOT NULL,
    currency_code        CHAR(3) NOT NULL,
    status               VARCHAR(20) NOT NULL DEFAULT 'pending',
    description          VARCHAR(300),
    transaction_date     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    value_date           DATE NOT NULL DEFAULT CURRENT_DATE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_txn_type
        CHECK (txn_type IN ('debit', 'credit', 'transfer', 'fee', 'reversal')),
    CONSTRAINT chk_txn_status
        CHECK (status IN ('pending', 'posted', 'failed', 'reversed')),
    CONSTRAINT chk_txn_amount_positive
        CHECK (amount > 0)
);

CREATE TABLE fraud_alerts (
    alert_id             BIGSERIAL PRIMARY KEY,
    transaction_id       BIGINT NOT NULL REFERENCES transactions(transaction_id) ON DELETE CASCADE,
    account_id           BIGINT NOT NULL REFERENCES accounts(account_id) ON DELETE CASCADE,
    customer_id          BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE CASCADE,
    alert_type           VARCHAR(60) NOT NULL,
    severity             VARCHAR(20) NOT NULL,
    score                NUMERIC(5,2) NOT NULL,
    status               VARCHAR(20) NOT NULL DEFAULT 'open',
    is_confirmed_fraud   BOOLEAN NOT NULL DEFAULT FALSE,
    triggered_by_rule    VARCHAR(120) NOT NULL,
    details              JSONB,
    reviewed_by_user_id  BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    reviewed_at          TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_alert_severity
        CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    CONSTRAINT chk_alert_status
        CHECK (status IN ('open', 'investigating', 'resolved', 'false_positive')),
    CONSTRAINT chk_alert_score
        CHECK (score >= 0 AND score <= 100)
);

CREATE TABLE audit_logs (
    audit_id             BIGSERIAL PRIMARY KEY,
    actor_user_id        BIGINT REFERENCES users(user_id) ON DELETE SET NULL,
    action               VARCHAR(80) NOT NULL,
    entity_name          VARCHAR(80) NOT NULL,
    entity_pk            VARCHAR(120) NOT NULL,
    operation_result     VARCHAR(20) NOT NULL,
    reason               VARCHAR(300),
    old_data             JSONB,
    new_data             JSONB,
    ip_address           INET,
    user_agent           VARCHAR(300),
    fraud_related        BOOLEAN NOT NULL DEFAULT FALSE,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_operation_result
        CHECK (operation_result IN ('success', 'failed'))
);

-- Required performance indexes
CREATE INDEX idx_transactions_account_id ON transactions(account_id);
CREATE INDEX idx_transactions_transaction_date ON transactions(transaction_date);

-- Supporting indexes
CREATE INDEX idx_role_permissions_permission_id ON role_permissions(permission_id);
CREATE INDEX idx_accounts_customer_id ON accounts(customer_id);
CREATE INDEX idx_fraud_alerts_transaction_id ON fraud_alerts(transaction_id);
CREATE INDEX idx_fraud_alerts_account_id ON fraud_alerts(account_id);
CREATE INDEX idx_audit_logs_actor_user_id ON audit_logs(actor_user_id);
CREATE INDEX idx_audit_logs_entity ON audit_logs(entity_name, entity_pk);
CREATE INDEX idx_audit_logs_created_at ON audit_logs(created_at);

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_users_set_updated_at
BEFORE UPDATE ON users
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_customers_set_updated_at
BEFORE UPDATE ON customers
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_accounts_set_updated_at
BEFORE UPDATE ON accounts
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();

COMMIT;

-- END FILE: secure_banking_schema.sql


-- =====================================================
-- BEGIN FILE: banking_transaction_procedures.sql (without demo calls)
-- =====================================================

-- Stored procedures for core banking transactions
-- Target: PostgreSQL
-- Run after secure_banking_schema.sql

BEGIN;

-- Deposit procedure
CREATE OR REPLACE PROCEDURE sp_deposit(
    IN p_account_id BIGINT,
    IN p_amount NUMERIC(18,2),
    IN p_initiated_by_user_id BIGINT DEFAULT NULL,
    IN p_description VARCHAR(300) DEFAULT 'Cash deposit'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_new_balance NUMERIC(18,2);
    v_txn_reference VARCHAR(40);
BEGIN
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Deposit amount must be greater than zero';
    END IF;

    -- Lock account row to prevent race conditions.
    SELECT balance
    INTO v_new_balance
    FROM accounts
    WHERE account_id = p_account_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Account % not found', p_account_id;
    END IF;

    v_new_balance := v_new_balance + p_amount;

    UPDATE accounts
    SET balance = v_new_balance,
        updated_at = NOW()
    WHERE account_id = p_account_id;

    v_txn_reference := 'DEP-' || TO_CHAR(NOW(), 'YYYYMMDDHH24MISSMS') || '-' || p_account_id;

    INSERT INTO transactions (
        txn_reference,
        account_id,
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
        v_txn_reference,
        p_account_id,
        p_initiated_by_user_id,
        'credit',
        p_amount,
        'PKR',
        'posted',
        p_description,
        NOW(),
        CURRENT_DATE
    );
END;
$$;


-- Withdraw procedure
CREATE OR REPLACE PROCEDURE sp_withdraw(
    IN p_account_id BIGINT,
    IN p_amount NUMERIC(18,2),
    IN p_initiated_by_user_id BIGINT DEFAULT NULL,
    IN p_description VARCHAR(300) DEFAULT 'Cash withdrawal'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_current_balance NUMERIC(18,2);
    v_new_balance NUMERIC(18,2);
    v_txn_reference VARCHAR(40);
BEGIN
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Withdrawal amount must be greater than zero';
    END IF;

    -- Lock account row to prevent race conditions.
    SELECT balance
    INTO v_current_balance
    FROM accounts
    WHERE account_id = p_account_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Account % not found', p_account_id;
    END IF;

    v_new_balance := v_current_balance - p_amount;

    IF v_new_balance < 0 THEN
        RAISE EXCEPTION 'Insufficient funds in account %', p_account_id;
    END IF;

    UPDATE accounts
    SET balance = v_new_balance,
        updated_at = NOW()
    WHERE account_id = p_account_id;

    v_txn_reference := 'WDL-' || TO_CHAR(NOW(), 'YYYYMMDDHH24MISSMS') || '-' || p_account_id;

    INSERT INTO transactions (
        txn_reference,
        account_id,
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
        v_txn_reference,
        p_account_id,
        p_initiated_by_user_id,
        'debit',
        p_amount,
        'PKR',
        'posted',
        p_description,
        NOW(),
        CURRENT_DATE
    );
END;
$$;


-- Transfer procedure
CREATE OR REPLACE PROCEDURE sp_transfer(
    IN p_from_account_id BIGINT,
    IN p_to_account_id BIGINT,
    IN p_amount NUMERIC(18,2),
    IN p_initiated_by_user_id BIGINT DEFAULT NULL,
    IN p_description VARCHAR(300) DEFAULT 'Account transfer'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_from_balance NUMERIC(18,2);
    v_to_balance NUMERIC(18,2);
    v_from_new_balance NUMERIC(18,2);
    v_debit_txn_reference VARCHAR(40);
    v_credit_txn_reference VARCHAR(40);
BEGIN
    IF p_amount IS NULL OR p_amount <= 0 THEN
        RAISE EXCEPTION 'Transfer amount must be greater than zero';
    END IF;

    IF p_from_account_id = p_to_account_id THEN
        RAISE EXCEPTION 'Source and destination accounts must be different';
    END IF;

    -- Lock accounts in deterministic order to reduce deadlock risk.
    IF p_from_account_id < p_to_account_id THEN
        PERFORM 1 FROM accounts WHERE account_id = p_from_account_id FOR UPDATE;
        PERFORM 1 FROM accounts WHERE account_id = p_to_account_id FOR UPDATE;
    ELSE
        PERFORM 1 FROM accounts WHERE account_id = p_to_account_id FOR UPDATE;
        PERFORM 1 FROM accounts WHERE account_id = p_from_account_id FOR UPDATE;
    END IF;

    SELECT balance INTO v_from_balance FROM accounts WHERE account_id = p_from_account_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Source account % not found', p_from_account_id;
    END IF;

    SELECT balance INTO v_to_balance FROM accounts WHERE account_id = p_to_account_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Destination account % not found', p_to_account_id;
    END IF;

    v_from_new_balance := v_from_balance - p_amount;
    IF v_from_new_balance < 0 THEN
        RAISE EXCEPTION 'Insufficient funds in source account %', p_from_account_id;
    END IF;

    UPDATE accounts
    SET balance = v_from_new_balance,
        updated_at = NOW()
    WHERE account_id = p_from_account_id;

    UPDATE accounts
    SET balance = v_to_balance + p_amount,
        updated_at = NOW()
    WHERE account_id = p_to_account_id;

    v_debit_txn_reference := 'TRF-D-' || TO_CHAR(NOW(), 'YYYYMMDDHH24MISSMS') || '-' || p_from_account_id;
    v_credit_txn_reference := 'TRF-C-' || TO_CHAR(NOW(), 'YYYYMMDDHH24MISSMS') || '-' || p_to_account_id;

    -- Debit leg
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
        v_debit_txn_reference,
        p_from_account_id,
        p_to_account_id,
        p_initiated_by_user_id,
        'transfer',
        p_amount,
        'PKR',
        'posted',
        p_description || ' (debit)',
        NOW(),
        CURRENT_DATE
    );

    -- Credit leg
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
        v_credit_txn_reference,
        p_to_account_id,
        p_from_account_id,
        p_initiated_by_user_id,
        'transfer',
        p_amount,
        'PKR',
        'posted',
        p_description || ' (credit)',
        NOW(),
        CURRENT_DATE
    );
END;
$$;

COMMIT;



-- END FILE: banking_transaction_procedures.sql (without demo calls)


-- =====================================================
-- BEGIN FILE: audit_logging_setup.sql (without sample DML)
-- =====================================================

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



-- END FILE: audit_logging_setup.sql (without sample DML)


-- =====================================================
-- BEGIN FILE: fraud_detection_setup.sql (without sample DML)
-- =====================================================

-- Basic Fraud Detection System for Banking Transactions
-- Target: PostgreSQL
-- Run after secure_banking_schema.sql

BEGIN;

-- Optional profile table to learn each customer's usual transaction location.
CREATE TABLE IF NOT EXISTS customer_location_profile (
    customer_id          BIGINT PRIMARY KEY REFERENCES customers(customer_id) ON DELETE CASCADE,
    usual_city           VARCHAR(80),
    usual_country        VARCHAR(80),
    txn_count            INTEGER NOT NULL DEFAULT 0,
    last_seen_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_customer_location_profile_country_city
    ON customer_location_profile(usual_country, usual_city);

CREATE INDEX IF NOT EXISTS idx_transactions_account_date
    ON transactions(account_id, transaction_date);


-- Risk scoring function + alert creation.
-- Location is received from backend using transaction-local settings:
--   SET LOCAL app.txn_city = 'Karachi';
--   SET LOCAL app.txn_country = 'Pakistan';
CREATE OR REPLACE FUNCTION fn_detect_transaction_fraud()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO public
AS $$
DECLARE
    v_customer_id BIGINT;
    v_score NUMERIC(5,2) := 0;
    v_rapid_count INTEGER := 0;
    v_city TEXT;
    v_country TEXT;
    v_usual_city TEXT;
    v_usual_country TEXT;
    v_rules TEXT[] := ARRAY[]::TEXT[];
    v_severity VARCHAR(20);
BEGIN
    -- Resolve customer owning the account.
    SELECT a.customer_id
    INTO v_customer_id
    FROM accounts a
    WHERE a.account_id = NEW.account_id;

    IF v_customer_id IS NULL THEN
        RETURN NEW;
    END IF;

    -- Rule 1: High-value transaction (> 200,000 PKR).
    IF NEW.amount > 200000 THEN
        v_score := v_score + 60;
        v_rules := array_append(v_rules, 'HIGH_VALUE_GT_200000');
    END IF;

    -- Rule 2: Multiple transactions within 1 minute on same account.
    -- If two or more prior rows exist in the previous minute window, current row is suspicious.
    SELECT COUNT(*)
    INTO v_rapid_count
    FROM transactions t
    WHERE t.account_id = NEW.account_id
      AND t.transaction_id <> NEW.transaction_id
      AND t.transaction_date >= (NEW.transaction_date - INTERVAL '1 minute')
      AND t.transaction_date <= NEW.transaction_date;

    IF v_rapid_count >= 2 THEN
        v_score := v_score + 25;
        v_rules := array_append(v_rules, 'RAPID_MULTIPLE_TXN_1_MIN');
    END IF;

    -- Rule 3: Unusual location compared to customer's profile.
    v_city := NULLIF(current_setting('app.txn_city', true), '');
    v_country := NULLIF(current_setting('app.txn_country', true), '');

    IF v_city IS NOT NULL OR v_country IS NOT NULL THEN
        SELECT usual_city, usual_country
        INTO v_usual_city, v_usual_country
        FROM customer_location_profile
        WHERE customer_id = v_customer_id;

        IF FOUND THEN
            IF (v_country IS DISTINCT FROM v_usual_country) OR (v_city IS DISTINCT FROM v_usual_city) THEN
                v_score := v_score + 30;
                v_rules := array_append(v_rules, 'UNUSUAL_LOCATION');
            END IF;

            UPDATE customer_location_profile
            SET updated_at = NOW(),
                last_seen_at = NOW(),
                txn_count = txn_count + 1
            WHERE customer_id = v_customer_id;
        ELSE
            INSERT INTO customer_location_profile (
                customer_id,
                usual_city,
                usual_country,
                txn_count,
                last_seen_at,
                created_at,
                updated_at
            ) VALUES (
                v_customer_id,
                v_city,
                v_country,
                1,
                NOW(),
                NOW(),
                NOW()
            );
        END IF;
    END IF;

    -- Cap score to 100.
    IF v_score > 100 THEN
        v_score := 100;
    END IF;

    -- Severity mapping.
    IF v_score >= 80 THEN
        v_severity := 'critical';
    ELSIF v_score >= 60 THEN
        v_severity := 'high';
    ELSIF v_score >= 30 THEN
        v_severity := 'medium';
    ELSIF v_score > 0 THEN
        v_severity := 'low';
    END IF;

    -- Create fraud alert only when at least one rule is triggered.
    IF v_score > 0 THEN
        INSERT INTO fraud_alerts (
            transaction_id,
            account_id,
            customer_id,
            alert_type,
            severity,
            score,
            status,
            is_confirmed_fraud,
            triggered_by_rule,
            details,
            created_at
        ) VALUES (
            NEW.transaction_id,
            NEW.account_id,
            v_customer_id,
            'rule_based_detection',
            v_severity,
            v_score,
            'open',
            FALSE,
            array_to_string(v_rules, ','),
            jsonb_build_object(
                'rules', v_rules,
                'rapid_txn_count_last_minute', v_rapid_count,
                'txn_city', v_city,
                'txn_country', v_country,
                'usual_city', v_usual_city,
                'usual_country', v_usual_country,
                'amount', NEW.amount,
                'transaction_date', NEW.transaction_date
            ),
            NOW()
        );
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_detect_transaction_fraud ON transactions;
CREATE TRIGGER trg_detect_transaction_fraud
AFTER INSERT ON transactions
FOR EACH ROW
EXECUTE FUNCTION fn_detect_transaction_fraud();

COMMIT;



-- END FILE: fraud_detection_setup.sql (without sample DML)


-- =====================================================
-- BEGIN FILE: rbac_setup_and_examples.sql (without placeholder examples)
-- =====================================================

-- RBAC setup and access-control examples for Secure Banking System
-- Target: PostgreSQL

BEGIN;

-- 1) Seed permissions catalog
INSERT INTO permissions (permission_code, permission_name, description)
VALUES
    ('view_accounts', 'View Accounts', 'Read account details and balances'),
    ('transfer_funds', 'Transfer Funds', 'Create transfer or debit transactions'),
    ('approve_transactions', 'Approve Transactions', 'Approve pending transactions'),
    ('view_fraud_alerts', 'View Fraud Alerts', 'Read fraud alerts and investigation status')
ON CONFLICT (permission_code) DO NOTHING;

-- 2) Map permissions to roles
-- Permission matrix:
-- Owner            : all permissions
-- Manager          : view_accounts, transfer_funds, approve_transactions, view_fraud_alerts
-- Finance Director : view_accounts, approve_transactions, view_fraud_alerts
-- Staff            : view_accounts
-- Cashier          : view_accounts, transfer_funds
-- Customer         : view_accounts, transfer_funds (restricted to own accounts in app queries)

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.role_id, p.permission_id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'view_accounts',
    'transfer_funds',
    'approve_transactions',
    'view_fraud_alerts'
)
WHERE r.role_name = 'Owner'
ON CONFLICT (role_id, permission_id) DO NOTHING;

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.role_id, p.permission_id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'view_accounts',
    'transfer_funds',
    'approve_transactions',
    'view_fraud_alerts'
)
WHERE r.role_name = 'Manager'
ON CONFLICT (role_id, permission_id) DO NOTHING;

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.role_id, p.permission_id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'view_accounts',
    'approve_transactions',
    'view_fraud_alerts'
)
WHERE r.role_name = 'Finance Director'
ON CONFLICT (role_id, permission_id) DO NOTHING;

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.role_id, p.permission_id
FROM roles r
JOIN permissions p ON p.permission_code IN ('view_accounts')
WHERE r.role_name = 'Staff'
ON CONFLICT (role_id, permission_id) DO NOTHING;

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.role_id, p.permission_id
FROM roles r
JOIN permissions p ON p.permission_code IN ('view_accounts', 'transfer_funds')
WHERE r.role_name = 'Cashier'
ON CONFLICT (role_id, permission_id) DO NOTHING;

INSERT INTO role_permissions (role_id, permission_id)
SELECT r.role_id, p.permission_id
FROM roles r
JOIN permissions p ON p.permission_code IN ('view_accounts', 'transfer_funds')
WHERE r.role_name = 'Customer'
ON CONFLICT (role_id, permission_id) DO NOTHING;

COMMIT;


-- 3) SQL GRANT / REVOKE examples (database-level privileges)
-- Create DB roles used by PostgreSQL privilege system.
CREATE ROLE bank_owner NOLOGIN;
CREATE ROLE bank_manager NOLOGIN;
CREATE ROLE bank_finance_director NOLOGIN;
CREATE ROLE bank_staff NOLOGIN;
CREATE ROLE bank_cashier NOLOGIN;
CREATE ROLE bank_customer NOLOGIN;

-- Let roles use and read objects in public schema.
GRANT USAGE ON SCHEMA public TO bank_owner, bank_manager, bank_finance_director, bank_staff, bank_cashier, bank_customer;

GRANT SELECT ON accounts TO bank_owner, bank_manager, bank_finance_director, bank_staff, bank_cashier;
GRANT SELECT (account_id, account_number, customer_id, account_type, currency_code, balance, status, opened_at)
ON accounts TO bank_customer;

GRANT SELECT, INSERT ON transactions TO bank_owner, bank_manager, bank_cashier;
GRANT SELECT, UPDATE (status) ON transactions TO bank_owner, bank_manager, bank_finance_director;
GRANT SELECT ON fraud_alerts TO bank_owner, bank_manager, bank_finance_director;

-- Revoke examples
REVOKE UPDATE ON accounts FROM bank_staff, bank_cashier;
REVOKE SELECT ON fraud_alerts FROM bank_customer, bank_cashier, bank_staff;
REVOKE UPDATE (status) ON transactions FROM bank_cashier;



-- END FILE: rbac_setup_and_examples.sql (without placeholder examples)


-- =====================================================
-- BEGIN FILE: seed_banking_inserts.sql
-- =====================================================

-- Seed data for Secure Banking System
-- Creates 200 customer logins, 200 customers, and 200 accounts (minimum 1 per customer)
-- Target: PostgreSQL

BEGIN;

-- Ensure required roles exist.
INSERT INTO roles (role_name, description)
VALUES
    ('Owner', 'System owner with full authority'),
    ('Manager', 'Branch operations and approvals'),
    ('Finance Director', 'Financial oversight and reporting'),
    ('Staff', 'General operations staff'),
    ('Cashier', 'Teller and cash operations'),
    ('Customer', 'Retail banking customer')
ON CONFLICT (role_name) DO NOTHING;

-- Insert demo bank authority users.
-- All demo users below use the same bcrypt hash for password verification in seeded environments.
-- Plain passwords for demo showcase are documented in demo_login_credentials.txt.
INSERT INTO users (
    role_id,
    username,
    email,
    password_hash,
    status,
    mfa_enabled,
    created_at,
    updated_at
)
SELECT
    r.role_id,
    v.username,
    v.email,
    '$2b$12$C6UzMDM.H6dfI/f/IKcEeO8Q5Q9M9YfN7kYMva9n32CuWHa3gwxTa',
    'active',
    TRUE,
    NOW(),
    NOW()
FROM (
    VALUES
        ('Owner', 'owner.admin', 'owner.admin@securebank.pk'),
        ('Manager', 'manager.main', 'manager.main@securebank.pk'),
        ('Finance Director', 'finance.director', 'finance.director@securebank.pk'),
        ('Staff', 'staff.ops01', 'staff.ops01@securebank.pk'),
        ('Staff', 'staff.ops02', 'staff.ops02@securebank.pk'),
        ('Staff', 'staff.ops03', 'staff.ops03@securebank.pk'),
        ('Cashier', 'cashier.front01', 'cashier.front01@securebank.pk'),
        ('Cashier', 'cashier.front02', 'cashier.front02@securebank.pk')
) AS v(role_name, username, email)
JOIN roles AS r
    ON r.role_name = v.role_name
ON CONFLICT (username) DO NOTHING;

-- Generate deterministic but realistic Pakistani names and credentials.
CREATE TEMP TABLE tmp_customer_seed AS
WITH name_lists AS (
    SELECT
        ARRAY[
            'Muhammad','Ahmed','Ali','Hassan','Hussain','Usman','Bilal','Adeel','Hamza','Zain',
            'Umar','Saad','Farhan','Ibrahim','Tariq','Noman','Imran','Asad','Kamran','Waleed',
            'Ayesha','Fatima','Zainab','Maryam','Hina','Sana','Noor','Iqra','Maham','Rabia',
            'Laiba','Areeba','Khadija','Amna','Anaya','Mehwish','Sidra','Nida','Komal','Eman'
        ] AS first_names,
        ARRAY[
            'Khan','Ahmed','Malik','Butt','Sheikh','Raza','Qureshi','Siddiqui','Farooq','Nawaz',
            'Javed','Shah','Abbasi','Chaudhry','Aslam','Mughal','Iqbal','Rizvi','Ansari','Hashmi',
            'Yousaf','Tanveer','Mirza','Awan','Baig','Dar','Jilani','Hussain','Rehman','Tahir'
        ] AS last_names,
        ARRAY['gmail.com','yahoo.com','outlook.com','hotmail.com','proton.me'] AS email_domains
),
seed AS (
    SELECT gs AS n, nl.first_names, nl.last_names, nl.email_domains
    FROM generate_series(1, 200) AS gs
    CROSS JOIN name_lists AS nl
)
SELECT
    n,
    first_names[((n - 1) % array_length(first_names, 1)) + 1] AS first_name,
    last_names[(((n - 1) * 3) % array_length(last_names, 1)) + 1] AS last_name,
    email_domains[(((n - 1) * 3) % array_length(email_domains, 1)) + 1] AS email_domain,
    'cust' || LPAD(n::text, 6, '0') AS customer_number,
    '+92' || '300' || LPAD((1000000 + n)::text, 7, '0') AS phone,
    (DATE '1965-01-01' + ((n * 137) % 14600))::date AS date_of_birth,
    LPAD((30000 + n)::text, 5, '0') || '-' || LPAD((1000000 + n * 37)::text, 7, '0') || '-' || ((n % 9) + 1)::text AS national_id,
    'PKA' || LPAD((7000000000000000 + n)::text, 16, '0') AS account_number,
    'PK' || LPAD((1000000000000000000000 + n)::text, 22, '0') AS iban,
    (ARRAY['savings','current','business'])[1 + ((n - 1) % 3)] AS account_type,
    (10000 + FLOOR(RANDOM() * 490001))::NUMERIC(18,2) AS opening_balance,
    LOWER(REGEXP_REPLACE(
        first_names[((n - 1) % array_length(first_names, 1)) + 1]
        || '.' ||
        last_names[(((n - 1) * 3) % array_length(last_names, 1)) + 1]
        || LPAD(n::text, 3, '0'),
        '[^a-zA-Z0-9.]', '', 'g'
    )) AS username
FROM seed;

-- Insert into users (login credentials table).
INSERT INTO users (
    role_id,
    username,
    email,
    password_hash,
    status,
    mfa_enabled,
    created_at,
    updated_at
)
SELECT
    r.role_id,
    t.username,
    t.username || '@' || t.email_domain,
    '$2b$12$C6UzMDM.H6dfI/f/IKcEeO8Q5Q9M9YfN7kYMva9n32CuWHa3gwxTa',
    'active',
    FALSE,
    NOW(),
    NOW()
FROM tmp_customer_seed AS t
CROSS JOIN roles AS r
WHERE r.role_name = 'Customer'
ORDER BY t.n;

-- Insert into customers and link each to its user.
INSERT INTO customers (
    customer_number,
    user_id,
    first_name,
    last_name,
    date_of_birth,
    national_id,
    phone,
    email,
    kyc_status,
    risk_profile_score,
    is_pep,
    created_at,
    updated_at
)
SELECT
    t.customer_number,
    u.user_id,
    t.first_name,
    t.last_name,
    t.date_of_birth,
    t.national_id,
    t.phone,
    u.email,
    CASE WHEN t.n % 7 = 0 THEN 'pending' ELSE 'verified' END,
    ROUND((RANDOM() * 40)::numeric, 2),
    FALSE,
    NOW(),
    NOW()
FROM tmp_customer_seed AS t
JOIN users AS u
    ON u.username = t.username
ORDER BY t.n;

-- Insert one account for each customer with PKR balance in range Rs 10,000 to Rs 500,000.
INSERT INTO accounts (
    account_number,
    iban,
    customer_id,
    account_type,
    currency_code,
    balance,
    status,
    opened_at,
    created_at,
    updated_at
)
SELECT
    t.account_number,
    t.iban,
    c.customer_id,
    t.account_type,
    'PKR',
    t.opening_balance,
    'active',
    NOW() - ((t.n % 365) || ' days')::interval,
    NOW(),
    NOW()
FROM tmp_customer_seed AS t
JOIN customers AS c
    ON c.customer_number = t.customer_number
ORDER BY t.n;

DROP TABLE tmp_customer_seed;

COMMIT;

-- Optional: quick login preview (sample credentials table)
-- SELECT r.role_name AS role,
--        u.username AS username,
--        u.password_hash AS password,
--        'Demo hash, replace with per-user bcrypt in production' AS notes
-- FROM users u
-- JOIN roles r ON r.role_id = u.role_id
-- WHERE r.role_name = 'Customer'
-- ORDER BY u.user_id
-- LIMIT 10;

-- END FILE: seed_banking_inserts.sql

