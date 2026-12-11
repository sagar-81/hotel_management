const { Sequelize } = require('sequelize');
const { env } = require('./environment');
const { logger } = require('./logger');

const sequelize = new Sequelize(env.DB_NAME, env.DB_USER, env.DB_PASSWORD, {
  host: env.DB_HOST,
  port: env.DB_PORT,
  dialect: 'mysql',
  logging: env.isDevelopment ? (sql) => logger.debug(sql) : false,
  pool: {
    max: 15,
    min: 2,
    acquire: 30000,
    idle: 10000,
  },
  define: {
    underscored: true,
    timestamps: true,
  },
  dialectOptions: env.DB_SSL
    ? {
        ssl: {
          rejectUnauthorized: false,
        },
      }
    : {},
});

sequelize.addHook('beforeValidate', (instance) => {
  const attrs = instance?.constructor?.rawAttributes;
  if (!attrs) return;
  const now = new Date();
  if (instance.isNewRecord) {
    if (attrs.createdAt && !instance.getDataValue('createdAt')) {
      instance.setDataValue('createdAt', now);
    }
    if (attrs.updatedAt && !instance.getDataValue('updatedAt')) {
      instance.setDataValue('updatedAt', now);
    }
  } else if (attrs.updatedAt) {
    instance.setDataValue('updatedAt', now);
  }
});

async function testDatabaseConnection() {
  await sequelize.authenticate();
  logger.info('MySQL connection established successfully');
}

async function closeDatabaseConnection() {
  await sequelize.close();
  logger.info('MySQL connection closed');
}

module.exports = {
  sequelize,
  testDatabaseConnection,
  closeDatabaseConnection,
};
