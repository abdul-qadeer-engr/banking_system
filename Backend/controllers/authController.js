const bcrypt = require('bcrypt');
const { pool } = require('../config/db');
const { signToken, blacklistToken } = require('../services/tokenService');
const { httpError } = require('../utils/httpError');

async function logLoginAttempt({ userId, username, isSuccess, failureReason, ipAddress, userAgent }) {
  await pool.query(
    `
      INSERT INTO login_attempts (user_id, username, is_success, failure_reason, ip_address, user_agent)
      VALUES ($1, $2, $3, $4, $5, $6)
    `,
    [userId || null, username, isSuccess, failureReason || null, ipAddress, userAgent || null]
  );
}

async function login(req, res, next) {
  const { username, password } = req.body;

  const { rows } = await pool.query(
    `
      SELECT u.user_id, u.username, u.password_hash, u.status, r.role_name
      FROM users u
      JOIN roles r ON r.role_id = u.role_id
      WHERE u.username = $1
      LIMIT 1
    `,
    [username]
  );

  const user = rows[0];
  const ipAddress = req.ip;
  const userAgent = req.headers['user-agent'];

  if (!user) {
    await logLoginAttempt({
      userId: null,
      username,
      isSuccess: false,
      failureReason: 'Invalid username/password',
      ipAddress,
      userAgent
    });
    return next(httpError(401, 'Invalid username or password'));
  }

  if (user.status !== 'active') {
    await logLoginAttempt({
      userId: user.user_id,
      username,
      isSuccess: false,
      failureReason: `User status is ${user.status}`,
      ipAddress,
      userAgent
    });
    return next(httpError(403, 'User is not active'));
  }

  const storedHash = (user.password_hash || '').toString().trim();
  const isValid = await bcrypt.compare(password, storedHash);
  if (!isValid) {
    await logLoginAttempt({
      userId: user.user_id,
      username,
      isSuccess: false,
      failureReason: 'Invalid username/password',
      ipAddress,
      userAgent
    });
    return next(httpError(401, 'Invalid username or password'));
  }

  await logLoginAttempt({
    userId: user.user_id,
    username,
    isSuccess: true,
    failureReason: null,
    ipAddress,
    userAgent
  });

  const token = signToken(user);

  return res.json({
    message: 'Login successful',
    token,
    user: {
      userId: user.user_id,
      username: user.username,
      role: user.role_name
    }
  });
}

async function logout(req, res) {
  blacklistToken(req.user.token);
  return res.json({ message: 'Logout successful' });
}

module.exports = { login, logout };
