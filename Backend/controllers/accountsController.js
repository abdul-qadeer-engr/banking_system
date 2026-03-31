const { pool } = require('../config/db');
const { invalidatePrefix } = require('../services/cacheService');

function buildAccountNumber() {
  const suffix = Math.floor(Math.random() * 1000000000)
    .toString()
    .padStart(9, '0');
  return `PKA${Date.now()}${suffix}`.slice(0, 34);
}

async function listAccounts(req, res) {
  const limit = Number(req.query.limit || 20);
  const offset = Number(req.query.offset || 0);

  if (req.user.role === 'Customer') {
    const { rows } = await pool.query(
      `
        SELECT a.*
        FROM accounts a
        JOIN customers c ON c.customer_id = a.customer_id
        WHERE c.user_id = $1
        ORDER BY a.account_id DESC
        LIMIT $2 OFFSET $3
      `,
      [req.user.userId, limit, offset]
    );

    return res.json({ data: rows, count: rows.length });
  }

  const { rows } = await pool.query(
    `
      SELECT *
      FROM accounts
      ORDER BY account_id DESC
      LIMIT $1 OFFSET $2
    `,
    [limit, offset]
  );

  return res.json({ data: rows, count: rows.length });
}

async function createAccount(req, res) {
  const {
    customerId,
    accountType,
    currencyCode,
    initialBalance = 0,
    accountNumber,
    iban = null
  } = req.body;

  const generatedAccountNumber = accountNumber || buildAccountNumber();

  const { rows } = await pool.query(
    `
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
      VALUES ($1, $2, $3, $4, $5, $6, 'active', NOW(), NOW(), NOW())
      RETURNING *
    `,
    [generatedAccountNumber, iban, customerId, accountType, currencyCode, initialBalance]
  );

  await invalidatePrefix('accounts:list');

  return res.status(201).json({ message: 'Account created', data: rows[0] });
}

module.exports = { listAccounts, createAccount };
