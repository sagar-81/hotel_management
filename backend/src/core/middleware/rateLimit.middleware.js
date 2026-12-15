const rateLimit = require('express-rate-limit');
const { env } = require('../../config/environment');

const shouldSkipRateLimit = (req) =>
  env.isTest || env.isDevelopment || req.method === 'OPTIONS';

const apiRateLimiter = rateLimit({
  windowMs: env.RATE_LIMIT_WINDOW_MS,
  max: env.RATE_LIMIT_MAX_REQUESTS,
  standardHeaders: true,
  legacyHeaders: false,
  skip: shouldSkipRateLimit,
  message: {
    success: false,
    message: 'Too many requests, please try again later',
    errors: [],
  },
});

const authRateLimiter = rateLimit({
  windowMs: env.RATE_LIMIT_WINDOW_MS,
  max: env.AUTH_RATE_LIMIT_MAX_REQUESTS,
  standardHeaders: true,
  legacyHeaders: false,
  skip: shouldSkipRateLimit,
  message: {
    success: false,
    message: 'Too many authentication attempts, please try again later',
    errors: [],
  },
});

module.exports = {
  apiRateLimiter,
  authRateLimiter,
};
