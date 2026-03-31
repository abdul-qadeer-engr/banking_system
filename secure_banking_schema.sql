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
