require('dotenv').config();
const express  = require('express');
const helmet   = require('helmet');
const cors     = require('cors');

const { createTransporter } = require('./email/email.service');
const { startConsumer, stopConsumer } = require('./consumers/kafka.consumer');
const logger   = require('./config/logger');

const app  = express();
const PORT = process.env.PORT || 3005;

app.use(helmet());
app.use(cors());
app.use(express.json());

app.get('/api/notifications/health', (req, res) => {
  res.json({ success: true, service: 'notification-service', timestamp: new Date().toISOString() });
});

app.use((err, req, res, next) => {
  logger.error('Unhandled error', { error: err.message });
  res.status(500).json({ success: false, message: 'Internal server error' });
});

async function start() {
  await createTransporter();
  await startConsumer();
  app.listen(PORT, () => logger.info(`Notification Service running`, { port: PORT }));
}

// Graceful shutdown
process.on('SIGTERM', async () => {
  logger.info('SIGTERM received — shutting down');
  await stopConsumer();
  process.exit(0);
});

start();
module.exports = app;
