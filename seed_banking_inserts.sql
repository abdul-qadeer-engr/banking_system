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
