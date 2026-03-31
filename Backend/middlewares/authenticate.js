const { verifyToken, isTokenBlacklisted } = require('../services/tokenService');
const { httpError } = require('../utils/httpError');

function authenticate(req, res, next) {
  const authHeader = req.headers.authorization || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : null;

  if (!token) {
    return next(httpError(401, 'Missing Bearer token'));
  }

  if (isTokenBlacklisted(token)) {
    return next(httpError(401, 'Token is logged out'));
  }

  try {
    const decoded = verifyToken(token);
    req.user = {
      userId: decoded.sub,
      role: decoded.role,
      username: decoded.username,
      token
    };
    return next();
  } catch (err) {
    return next(httpError(401, 'Invalid or expired token'));
  }
}

module.exports = { authenticate };
