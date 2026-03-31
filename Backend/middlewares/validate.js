const { httpError } = require('../utils/httpError');

function validate(schema, source = 'body') {
  return (req, res, next) => {
    const parsed = schema.safeParse(req[source]);

    if (!parsed.success) {
      return next(httpError(400, JSON.stringify(parsed.error.issues)));
    }

    req[source] = parsed.data;
    return next();
  };
}

module.exports = { validate };
