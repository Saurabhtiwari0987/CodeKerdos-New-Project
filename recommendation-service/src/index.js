require('dotenv').config();
const express = require('express');
const helmet  = require('helmet');
const cors    = require('cors');
const morgan  = require('morgan');

const { connectDB }    = require('./config/database');
const { startConsumer } = require('./consumers/kafka.consumer');
const recRoutes        = require('./routes/recommendation.routes');
const logger           = require('./config/logger');

const app  = express();
const PORT = process.env.PORT || 3006;

app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(morgan('combined', { stream: { write: msg => logger.info(msg.trim()) } }));

app.use('/api/recommendations', recRoutes);

app.use((err, req, res, next) => {
  logger.error('Unhandled error', { error: err.message });
  res.status(500).json({ success: false, message: 'Internal server error' });
});

async function start() {
  await connectDB();
  await startConsumer();
  app.listen(PORT, () => logger.info('Recommendation Service running', { port: PORT }));
}

process.on('SIGTERM', () => process.exit(0));
start();
module.exports = app;
