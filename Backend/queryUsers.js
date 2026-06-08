const { pool } = require('./config/db');

(async () => {
  try {
    const { rows } = await pool.query(`
      SELECT u.user_id, u.username, u.status, u.password_hash, u.role_id, r.role_name
      FROM users u
      LEFT JOIN roles r ON r.role_id = u.role_id
      WHERE u.username ILIKE '%ceo%'
      LIMIT 20
    `);
    console.log(rows);
  } catch (err) {
    console.error('Query error:', err.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
})();
