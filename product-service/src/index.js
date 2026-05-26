require('dotenv').config();
const express = require('express');
const helmet  = require('helmet');
const cors    = require('cors');
const morgan  = require('morgan');

const { connectDB }      = require('./config/database');
const { connectRedis }   = require('./cache/redis.client');
const { connectProducer } = require('./config/kafka');
const productRoutes      = require('./routes/product.routes');
const logger             = require('./config/logger');

const app  = express();
const PORT = process.env.PORT || 3003;

app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(morgan('combined', { stream: { write: msg => logger.info(msg.trim()) } }));

app.use('/api/products', productRoutes);

app.use((err, req, res, next) => {
  logger.error('Unhandled error', { error: err.message });
  res.status(500).json({ success: false, message: 'Internal server error' });
});

async function start() {
  await connectDB();
  await connectRedis();
  await connectProducer();
  app.listen(PORT, () => logger.info(`Product Service running`, { port: PORT }));
}

start();
module.exports = app;
