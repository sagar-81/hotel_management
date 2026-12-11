const { env } = require('./environment');

const corsOptions = {
  origin: (origin, callback) => {
    // Allow requests without an Origin header (mobile apps, desktop clients, curl, health checks)
    if (!origin) {
      callback(null, true);
      return;
    }

    if (env.corsOriginsList.includes('*') || env.corsOriginsList.includes(origin)) {
      callback(null, true);
      return;
    }

    // In local development, allow localhost and local Wi-Fi LAN IP origins.
    if (
      !env.isProduction &&
      /^https?:\/\/(localhost|127\.0\.0\.1|192\.168\.\d+\.\d+|10\.\d+\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+)(:\d+)?$/i.test(
        origin,
      )
    ) {
      callback(null, true);
      return;
    }

    callback(new Error(`Origin ${origin} is not allowed by CORS`));
  },
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Request-Id', 'X-Hotel-Id'],
  exposedHeaders: ['X-Request-Id'],
  maxAge: 86400,
};

module.exports = { corsOptions };
