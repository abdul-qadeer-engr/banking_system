const bcrypt = require('bcrypt');
const { pool } = require('./config/db');

async function resetAll() {
  try {
    const hash = await bcrypt.hash('password', 12);
    console.log('Generated hash:', hash);
    const res = await pool.query('UPDATE users SET password_hash = $1', [hash]);
    console.log('Updated rows:', res.rowCount);
  } catch (err) {
    console.error('Error resetting passwords:', err.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

if (require.main === module) {
  resetAll();
}
