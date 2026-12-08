const pino = require('pino');
const { env } = require('./environment');

const transport = env.isDevelopment
  ? {
      target: 'pino-pretty',
      options: {
        colorize: true,
        translateTime: 'SYS:standard',
        ignore: 'pid,hostname',
      },
    }
  : undefined;

const logger = pino({
  level: env.isTest ? 'silent' : env.LOG_LEVEL,
  redact: {
    paths: [
      'req.headers.authorization',
      'req.headers.cookie',
      '*.password',
      '*.passwordHash',
      '*.password_hash',
      '*.refreshToken',
      '*.refresh_token',
      '*.accessToken',
      '*.access_token',
      '*.token',
      '*.tokenHash',
    ],
    censor: '[REDACTED]',
  },
  ...(transport ? { transport } : {}),
});

module.exports = { logger };
