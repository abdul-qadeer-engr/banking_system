const { httpError } = require('../utils/httpError');

function authorize(allowedRoles) {
  return (req, res, next) => {
    if (!req.user) {
      return next(httpError(401, 'Authentication required'));
    }

    if (!allowedRoles.includes(req.user.role)) {
      return next(httpError(403, 'Forbidden: insufficient role permissions'));
    }

    return next();
  };
}

module.exports = { authorize };
