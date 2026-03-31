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


-- Example calls
-- 1) Deposit (transaction block)
BEGIN;
CALL sp_deposit(1, 5000.00, 1, 'Counter deposit');
COMMIT;

-- 2) Withdraw (rollback on failure)
BEGIN;
CALL sp_withdraw(1, 2000.00, 1, 'ATM withdrawal');
COMMIT;
-- If an exception occurs, run:
-- ROLLBACK;

-- 3) Transfer (atomic: both account updates succeed or none)
BEGIN;
CALL sp_transfer(1, 2, 1500.00, 1, 'Mobile app transfer');
COMMIT;
-- If an exception occurs, run:
-- ROLLBACK;

-- 4) Verify balances and latest transaction rows
SELECT account_id, balance, updated_at
FROM accounts
WHERE account_id IN (1, 2)
ORDER BY account_id;

SELECT transaction_id, txn_reference, account_id, counterparty_account_id, txn_type, amount, status, transaction_date
FROM transactions
WHERE account_id IN (1, 2)
ORDER BY transaction_id DESC
LIMIT 10;
