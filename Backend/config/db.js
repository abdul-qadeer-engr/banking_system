const { Pool } = require('pg');
const { env } = require('./env');

const pool = new Pool({
  connectionString: env.databaseUrl,
  max: env.pgPoolMax,
  min: env.pgPoolMin,
  idleTimeoutMillis: env.pgIdleTimeoutMs,
  connectionTimeoutMillis: env.pgConnectionTimeoutMs,
  allowExitOnIdle: false,
  ssl: env.nodeEnv === 'production' ? { rejectUnauthorized: true } : false
});

pool.on('error', (err) => {
  console.error('Unexpected PG pool error:', err.message);
});

module.exports = { pool };
