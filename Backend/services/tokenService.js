const jwt = require('jsonwebtoken');
const { env } = require('../config/env');

// In-memory blacklist for demo. Replace with Redis or DB table in production.
const blacklistedTokens = new Set();

function signToken(user) {
  const payload = {
    sub: user.user_id,
    role: user.role_name,
    username: user.username
  };

  return jwt.sign(payload, env.jwtSecret, { expiresIn: env.jwtExpiresIn });
}

function verifyToken(token) {
  return jwt.verify(token, env.jwtSecret);
}

function blacklistToken(token) {
  blacklistedTokens.add(token);
}

function isTokenBlacklisted(token) {
  return blacklistedTokens.has(token);
}

module.exports = {
  signToken,
  verifyToken,
  blacklistToken,
  isTokenBlacklisted
};
