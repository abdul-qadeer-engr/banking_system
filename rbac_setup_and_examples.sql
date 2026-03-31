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


-- 4) Application query patterns enforcing RBAC
-- Replace :actor_user_id and other placeholders from your API layer.

-- A) Check if user has a specific permission
SELECT EXISTS (
    SELECT 1
    FROM users u
    JOIN role_permissions rp ON rp.role_id = u.role_id
    JOIN permissions p ON p.permission_id = rp.permission_id
    WHERE u.user_id = :actor_user_id
      AND p.permission_code = :required_permission
) AS allowed;

-- B) View accounts with customer-scope restriction
-- Customers can only see their own accounts; staff roles with view_accounts can see all.
SELECT a.*
FROM accounts a
JOIN customers c ON c.customer_id = a.customer_id
JOIN users actor ON actor.user_id = :actor_user_id
WHERE
    (
        EXISTS (
            SELECT 1
            FROM role_permissions rp
            JOIN permissions p ON p.permission_id = rp.permission_id
            WHERE rp.role_id = actor.role_id
              AND p.permission_code = 'view_accounts'
        )
        AND actor.role_id <> (SELECT role_id FROM roles WHERE role_name = 'Customer')
    )
    OR
    (
        actor.role_id = (SELECT role_id FROM roles WHERE role_name = 'Customer')
        AND c.user_id = actor.user_id
    );

-- C) Transfer funds only if actor has transfer_funds permission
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
SELECT
    :txn_reference,
    :from_account_id,
    :to_account_id,
    :actor_user_id,
    'transfer',
    :amount,
    'PKR',
    'pending',
    :description,
    NOW(),
    CURRENT_DATE
WHERE EXISTS (
    SELECT 1
    FROM users u
    JOIN role_permissions rp ON rp.role_id = u.role_id
    JOIN permissions p ON p.permission_id = rp.permission_id
    WHERE u.user_id = :actor_user_id
      AND p.permission_code = 'transfer_funds'
);

-- D) Approve transaction only for roles with approve_transactions
UPDATE transactions t
SET status = 'posted'
WHERE t.transaction_id = :transaction_id
  AND t.status = 'pending'
  AND EXISTS (
      SELECT 1
      FROM users u
      JOIN role_permissions rp ON rp.role_id = u.role_id
      JOIN permissions p ON p.permission_id = rp.permission_id
      WHERE u.user_id = :actor_user_id
        AND p.permission_code = 'approve_transactions'
  );

-- E) View fraud alerts only if role has view_fraud_alerts
SELECT fa.*
FROM fraud_alerts fa
WHERE EXISTS (
    SELECT 1
    FROM users u
    JOIN role_permissions rp ON rp.role_id = u.role_id
    JOIN permissions p ON p.permission_id = rp.permission_id
    WHERE u.user_id = :actor_user_id
      AND p.permission_code = 'view_fraud_alerts'
);
