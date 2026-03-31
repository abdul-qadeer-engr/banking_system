const { pool } = require('../config/db');
const { invalidatePrefix } = require('../services/cacheService');

async function withDbTransaction(work) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

async function deposit(req, res) {
  const { accountId, amount, description } = req.body;

  await withDbTransaction(async (client) => {
    await client.query("SELECT set_config('app.current_user_id', $1, true)", [String(req.user.userId)]);
    await client.query("SELECT set_config('app.client_ip', $1, true)", [req.ip]);

    await client.query('CALL sp_deposit($1, $2, $3, $4)', [
      accountId,
      amount,
      req.user.userId,
      description || 'API deposit'
    ]);
  });

  await Promise.all([
    invalidatePrefix('accounts:list'),
    invalidatePrefix('audit-logs:list'),
    invalidatePrefix('fraud-alerts:list')
  ]);

  return res.status(201).json({ message: 'Deposit completed' });
}

async function withdraw(req, res) {
  const { accountId, amount, description } = req.body;

  await withDbTransaction(async (client) => {
    await client.query("SELECT set_config('app.current_user_id', $1, true)", [String(req.user.userId)]);
    await client.query("SELECT set_config('app.client_ip', $1, true)", [req.ip]);

    await client.query('CALL sp_withdraw($1, $2, $3, $4)', [
      accountId,
      amount,
      req.user.userId,
      description || 'API withdrawal'
    ]);
  });

  await Promise.all([
    invalidatePrefix('accounts:list'),
    invalidatePrefix('audit-logs:list'),
    invalidatePrefix('fraud-alerts:list')
  ]);

  return res.status(201).json({ message: 'Withdrawal completed' });
}

async function transfer(req, res) {
  const { fromAccountId, toAccountId, amount, description, txnCity, txnCountry } = req.body;

  await withDbTransaction(async (client) => {
    await client.query("SELECT set_config('app.current_user_id', $1, true)", [String(req.user.userId)]);
    await client.query("SELECT set_config('app.client_ip', $1, true)", [req.ip]);

    if (txnCity) {
      await client.query("SELECT set_config('app.txn_city', $1, true)", [txnCity]);
    }
    if (txnCountry) {
      await client.query("SELECT set_config('app.txn_country', $1, true)", [txnCountry]);
    }

    await client.query('CALL sp_transfer($1, $2, $3, $4, $5)', [
      fromAccountId,
      toAccountId,
      amount,
      req.user.userId,
      description || 'API transfer'
    ]);
  });

  await Promise.all([
    invalidatePrefix('accounts:list'),
    invalidatePrefix('audit-logs:list'),
    invalidatePrefix('fraud-alerts:list')
  ]);

  return res.status(201).json({ message: 'Transfer completed' });
}

module.exports = { deposit, withdraw, transfer };
