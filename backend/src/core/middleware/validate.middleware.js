const { ValidationError } = require('../errors/AppError');

function validateRequest(schemas) {
  return (req, _res, next) => {
    const errors = [];

    if (schemas.params) {
      const result = schemas.params.safeParse(req.params);
      if (!result.success) {
        result.error.issues.forEach((issue) => {
          errors.push({
            field: `params.${issue.path.join('.')}`,
            message: issue.message,
          });
        });
      } else {
        req.params = result.data;
      }
    }

    if (schemas.query) {
      const result = schemas.query.safeParse(req.query);
      if (!result.success) {
        result.error.issues.forEach((issue) => {
          errors.push({
            field: `query.${issue.path.join('.')}`,
            message: issue.message,
          });
        });
      } else {
        Object.defineProperty(req, 'query', {
          value: result.data,
          writable: true,
          configurable: true,
        });
      }
    }

    if (schemas.body) {
      const result = schemas.body.safeParse(req.body);
      if (!result.success) {
        result.error.issues.forEach((issue) => {
          errors.push({
            field: issue.path.join('.'),
            message: issue.message,
          });
        });
      } else {
        req.body = result.data;
      }
    }

    if (errors.length > 0) {
      next(new ValidationError('Validation failed', errors));
      return;
    }

    next();
  };
}

module.exports = { validateRequest };
