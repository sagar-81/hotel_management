const http = require('http');
const { createApp } = require('./app');
const {
  closeDatabaseConnection,
  testDatabaseConnection,
} = require('./config/database');
const { env } = require('./config/environment');
const { logger } = require('./config/logger');
require('./database/models');
const { startSubscriptionExpiryJob } = require('./jobs/subscriptionExpiry.job');
const { initializeSocketIO } = require('./realtime/socket');

async function bootstrap() {
  try {
    await testDatabaseConnection();

    const app = createApp();
    const server = http.createServer(app);

    initializeSocketIO(server);
    const expiryTimer = env.isTest ? null : startSubscriptionExpiryJob();

    server.listen(env.PORT, '0.0.0.0', () => {
      logger.info(
        `HotelFlow API running on port ${env.PORT} (${env.NODE_ENV}) at ${env.API_PREFIX}`,
      );
      logger.info(`Swagger docs available at http://localhost:${env.PORT}/docs`);
    });

    const shutdown = async (signal) => {
      logger.info(`Received ${signal}. Starting graceful shutdown...`);
      if (expiryTimer) {
        clearInterval(expiryTimer);
      }
      server.close(async () => {
        await closeDatabaseConnection();
        logger.info('HTTP server and database connections closed');
        process.exit(0);
      });
    };

    process.on('SIGINT', () => void shutdown('SIGINT'));
    process.on('SIGTERM', () => void shutdown('SIGTERM'));
  } catch (error) {
    logger.fatal({ err: error }, 'Failed to start HotelFlow backend');
    process.exit(1);
  }
}

void bootstrap();
