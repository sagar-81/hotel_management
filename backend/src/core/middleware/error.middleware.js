const {
  ForeignKeyConstraintError,
  UniqueConstraintError,
  ValidationError: SequelizeValidationError,
} = require('sequelize');
const { ZodError } = require('zod');
const { env } = require('../../config/environment');
const { logger } = require('../../config/logger');
const { AppError, NotFoundError } = require('../errors/AppError');
const {
  buildCurlCommand,
  redactValue,
  saveErrorCurlLog,
} = require('../utils/curlLogger');

function notFoundMiddleware(req, _res, next) {
  next(new NotFoundError(`Route ${req.method} ${req.originalUrl} not found`));
}

function logRequestError({ req, statusCode, message, errors = [], err = null }) {
  const curl = buildCurlCommand(req);
  const safeBody =
    req.body && typeof req.body === 'object' && Object.keys(req.body).length > 0
      ? redactValue(req.body)
      : undefined;

  const logMeta = {
    requestId: req.requestId,
    method: req.method,
    path: req.originalUrl,
    statusCode,
    ...(safeBody ? { body: safeBody } : {}),
    ...(errors.length > 0 ? { errors } : {}),
    curl,
    ...(err ? { err } : {}),
  };

  if (statusCode >= 500) {
    logger.error(logMeta, message);
  } else {
    logger.warn(logMeta, message);
  }

  if (!env.isTest) {
    void saveErrorCurlLog({
      requestId: req.requestId,
      statusCode,
      message,
      errors,
      req,
    });
  }
}

function errorMiddleware(err, req, res, _next) {
  if (err instanceof AppError) {
    logRequestError({
      req,
      statusCode: err.statusCode,
      message: err.message,
      errors: err.errors,
      err: err.statusCode >= 500 ? err : null,
    });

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

    logRequestError({
      req,
      statusCode: 422,
      message: 'Validation failed',
      errors,
    });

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

    logRequestError({
      req,
      statusCode: 409,
      message: 'Resource already exists',
      errors,
    });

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

    logRequestError({
      req,
      statusCode: 422,
      message: 'Database validation failed',
      errors,
    });

    return res.status(422).json({
      success: false,
      message: 'Database validation failed',
      errors,
    });
  }

  if (err instanceof ForeignKeyConstraintError) {
    logRequestError({
      req,
      statusCode: 400,
      message: 'Invalid reference to related resource',
    });

    return res.status(400).json({
      success: false,
      message: 'Invalid reference to related resource',
      errors: [],
    });
  }

  logRequestError({
    req,
    statusCode: 500,
    message: err.message || 'Unhandled internal server error',
    err,
  });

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
