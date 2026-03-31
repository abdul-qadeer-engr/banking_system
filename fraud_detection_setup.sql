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


-- Sample transaction inserts to test fraud rules
-- Example A: High-value transaction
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
) VALUES (
    'TXN-FRAUD-DEMO-HIGH-0001',
    1,
    2,
    1,
    'transfer',
    250000.00,
    'PKR',
    'posted',
    'High value transfer test',
    NOW(),
    CURRENT_DATE
)
ON CONFLICT (txn_reference) DO NOTHING;

-- Example B: Rapid multiple transactions within 1 minute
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
VALUES
    ('TXN-FRAUD-DEMO-RAPID-0001', 1, 1, 'debit', 1200.00, 'PKR', 'posted', 'Rapid test 1', NOW() - INTERVAL '40 seconds', CURRENT_DATE),
    ('TXN-FRAUD-DEMO-RAPID-0002', 1, 1, 'debit', 1300.00, 'PKR', 'posted', 'Rapid test 2', NOW() - INTERVAL '20 seconds', CURRENT_DATE),
    ('TXN-FRAUD-DEMO-RAPID-0003', 1, 1, 'debit', 1400.00, 'PKR', 'posted', 'Rapid test 3', NOW(), CURRENT_DATE)
ON CONFLICT (txn_reference) DO NOTHING;

-- Example C: Unusual location (set app-level location context before insert)
BEGIN;
SET LOCAL app.txn_city = 'Peshawar';
SET LOCAL app.txn_country = 'Pakistan';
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
) VALUES (
    'TXN-FRAUD-DEMO-LOC-0001',
    1,
    1,
    'debit',
    5000.00,
    'PKR',
    'posted',
    'Unusual location test',
    NOW(),
    CURRENT_DATE
)
ON CONFLICT (txn_reference) DO NOTHING;
COMMIT;

-- View generated alerts
SELECT
    alert_id,
    transaction_id,
    account_id,
    customer_id,
    alert_type,
    severity,
    score,
    status,
    triggered_by_rule,
    created_at,
    details
FROM fraud_alerts
ORDER BY alert_id DESC
LIMIT 25;
