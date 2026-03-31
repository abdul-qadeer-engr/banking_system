const fs = require('fs');

delete process.env.DATABASE_URL;
require('dotenv').config({ path: 'Backend/.env' });

const { Pool } = require('pg');
const pool = new Pool({ connectionString: process.env.DATABASE_URL, ssl: false });

(async () => {
  // Clear any previously aborted transaction state for this session.
  await pool.query('ROLLBACK').catch(() => {});

  const sql = fs.readFileSync('pgadmin_full_setup_clean.sql', 'utf8');
  await pool.query(sql);
  console.log('LOAD_OK pgadmin_full_setup_clean.sql executed successfully');

  const counts = await pool.query(
    "SELECT (SELECT COUNT(*)::int FROM users) AS users_count, (SELECT COUNT(*)::int FROM customers) AS customers_count, (SELECT COUNT(*)::int FROM accounts) AS accounts_count"
  );
  console.log('POST_LOAD_COUNTS', counts.rows[0]);

  await pool.end();
})().catch(async (err) => {
  console.error('LOAD_ERR', err.message);
  try {
    await pool.end();
  } catch (_) {
    // ignore close error
  }
  process.exit(1);
});
