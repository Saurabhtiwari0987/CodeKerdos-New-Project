const { Sequelize } = require('sequelize');
const logger = require('./logger');

const sequelize = new Sequelize(
  process.env.DB_NAME,
  process.env.DB_USER,
  process.env.DB_PASSWORD,
  {
    host: process.env.DB_HOST,
    port: parseInt(process.env.DB_PORT) || 5432,
    dialect: 'postgres',
    logging: (msg) => logger.debug(msg),
    pool: {
      max: 10,
      min: 0,
      acquire: 30000,
      idle: 10000
    },
    dialectOptions: {
      connectTimeout: 10000
    }
  }
);

async function connectDB() {
  try {
    await sequelize.authenticate();
    logger.info('PostgreSQL connected');
    await sequelize.sync({ alter: process.env.NODE_ENV === 'development' });
    logger.info('Models synchronized');
  } catch (err) {
    logger.error('DB connection failed', { error: err.message });
    process.exit(1);
  }
}

module.exports = { sequelize, connectDB };
