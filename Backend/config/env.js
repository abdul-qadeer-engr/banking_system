const dotenv = require('dotenv');
const path = require('path');

// Ensure we load the Backend/.env file even when the process cwd is the repository root
dotenv.config({ path: path.join(__dirname, '..', '.env') });

const env = {
  // Prefer APP_PORT to avoid conflicts with system-wide PORT (e.g., PostgreSQL)
  port: Number(process.env.APP_PORT || process.env.PORT || 5000),
  nodeEnv: process.env.NODE_ENV || 'development',
  databaseUrl: process.env.DATABASE_URL,
  redisUrl: process.env.REDIS_URL || '',
  jwtSecret: process.env.JWT_SECRET,
  jwtExpiresIn: process.env.JWT_EXPIRES_IN || '8h',
  pgPoolMax: Number(process.env.PG_POOL_MAX || 20),
  pgPoolMin: Number(process.env.PG_POOL_MIN || 2),
  pgIdleTimeoutMs: Number(process.env.PG_IDLE_TIMEOUT_MS || 30000),
  pgConnectionTimeoutMs: Number(process.env.PG_CONNECTION_TIMEOUT_MS || 3000),
  apiRateLimitWindowMs: Number(process.env.API_RATE_LIMIT_WINDOW_MS || 60000),
  apiRateLimitMax: Number(process.env.API_RATE_LIMIT_MAX || 120),
  authRateLimitWindowMs: Number(process.env.AUTH_RATE_LIMIT_WINDOW_MS || 600000),
  authRateLimitMax: Number(process.env.AUTH_RATE_LIMIT_MAX || 8)
};

if (!env.databaseUrl) {
  throw new Error('DATABASE_URL is required');
}

if (!env.jwtSecret) {
  throw new Error('JWT_SECRET is required');
}

module.exports = { env };
