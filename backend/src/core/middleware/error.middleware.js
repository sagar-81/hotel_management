const {
  ForeignKeyConstraintError,
  UniqueConstraintError,
  ValidationError: SequelizeValidationError,
} = require('sequelize');
const { ZodError } = require('zod');
const { env } = require('../../config/environment');
const { logger } = require('../../config/logger');
const { AppError, NotFoundError } = require('../errors/AppError');

function notFoundMiddleware(req, _res, next) {
  next(new NotFoundError(`Route ${req.method} ${req.originalUrl} not found`));
}

function errorMiddleware(err, req, res, _next) {
  if (err instanceof AppError) {
    if (err.statusCode >= 500) {
      logger.error(
        { err, requestId: req.requestId, path: req.originalUrl },
        err.message,
      );
    } else {
      logger.warn(
        { requestId: req.requestId, path: req.originalUrl, statusCode: err.statusCode },
        err.message,
      );
    }

    return res.status(err.statusCode).json({
      success: false,
      message: err.message,
      errors: err.errors,
    });
  }

  if (err instanceof ZodError) {
    const errors = err.issues.map((issue) => ({
      field: issue.path.join('.'),
      message: issue.message,
    }));

    return res.status(422).json({
      success: false,
      message: 'Validation failed',
      errors,
    });
  }

  if (err instanceof UniqueConstraintError) {
    const errors = err.errors.map((e) => ({
      field: e.path ?? undefined,
      message: e.message,
    }));

    return res.status(409).json({
      success: false,
      message: 'Resource already exists',
      errors,
    });
  }

  if (err instanceof SequelizeValidationError) {
    const errors = err.errors.map((e) => ({
      field: e.path ?? undefined,
      message: e.message,
    }));

    return res.status(422).json({
      success: false,
      message: 'Database validation failed',
      errors,
    });
  }

  if (err instanceof ForeignKeyConstraintError) {
    return res.status(400).json({
      success: false,
      message: 'Invalid reference to related resource',
      errors: [],
    });
  }

  logger.error(
    { err, requestId: req.requestId, path: req.originalUrl },
    'Unhandled internal server error',
  );

  return res.status(500).json({
    success: false,
    message: env.isProduction
      ? 'An unexpected internal server error occurred'
      : err.message || 'Internal server error',
    errors: [],
  });
}

module.exports = {
  notFoundMiddleware,
  errorMiddleware,
};
