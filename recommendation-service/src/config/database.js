const mongoose = require('mongoose');
const logger   = require('./logger');

async function connectDB() {
  try {
    await mongoose.connect(process.env.MONGO_URI, { serverSelectionTimeoutMS: 5000 });
    logger.info('MongoDB connected (recommendation-db)');
  } catch (err) {
    logger.error('MongoDB connection failed', { error: err.message });
    process.exit(1);
  }
}
module.exports = { connectDB };
