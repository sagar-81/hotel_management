const path = require('path');
const cors = require('cors');
const express = require('express');
const helmet = require('helmet');
const pinoHttp = require('pino-http');
const swaggerUi = require('swagger-ui-express');
const { corsOptions } = require('./config/cors');
const { env } = require('./config/environment');
const { logger } = require('./config/logger');
const { swaggerSpec } = require('./config/swagger');
const {
  errorMiddleware,
  notFoundMiddleware,
} = require('./core/middleware/error.middleware');
const { apiRateLimiter } = require('./core/middleware/rateLimit.middleware');
const { requestIdMiddleware } = require('./core/middleware/requestId.middleware');
const { apiV1Router } = require('./routes');

function createApp() {
  const app = express();

  app.set('trust proxy', 1);
  app.disable('x-powered-by');

  // Security & request context
  app.use(requestIdMiddleware);
  app.use(
    helmet({
      frameguard: { action: 'deny' },
      noSniff: true,
      referrerPolicy: { policy: 'no-referrer' },
      crossOriginResourcePolicy: { policy: 'cross-origin' },
    }),
  );
  app.use(cors(corsOptions));

  // Structured HTTP logging
  app.use(
    pinoHttp({
      logger,
      genReqId: (req) => req.requestId ?? '',
      autoLogging: !env.isTest,
    }),
  );

  // Body parsing with size limits (supports base64 image uploads up to ~5MB)
  app.use(express.json({ limit: '8mb' }));
  app.use(express.urlencoded({ extended: true, limit: '8mb' }));

  // Serve uploaded hotel & dish photos with open CORS/CORP for Web CanvasKit & mobile
  app.use(
    '/uploads',
    (_req, res, next) => {
      res.setHeader('Access-Control-Allow-Origin', '*');
      res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
      next();
    },
    express.static(path.resolve(__dirname, '../uploads')),
  );

  // Global rate limiter
  app.use(apiRateLimiter);

  // Swagger / OpenAPI documentation (disabled in production to prevent API enumeration)
  if (!env.isProduction) {
    app.use('/docs', swaggerUi.serve, swaggerUi.setup(swaggerSpec));
    app.get('/docs.json', (_req, res) => {
      res.setHeader('Content-Type', 'application/json');
      res.send(swaggerSpec);
    });
  }

  // Versioned REST API
  app.use(env.API_PREFIX, apiV1Router);

  // 404 & centralized error handling
  app.use(notFoundMiddleware);
  app.use(errorMiddleware);

  return app;
}

module.exports = { createApp };
