require('dotenv').config();
const express = require('express');
const helmet  = require('helmet');
const cors    = require('cors');
const morgan  = require('morgan');

const { connectDB }      = require('./config/database');
const { connectProducer } = require('./config/kafka');
const authRoutes         = require('./routes/auth.routes');
const logger             = require('./config/logger');

const app  = express();
const PORT = process.env.PORT || 3001;

app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(morgan('combined', { stream: { write: msg => logger.info(msg.trim()) } }));

app.use('/api/auth', authRoutes);

app.use((err, req, res, next) => {
  logger.error('Unhandled error', { error: err.message });
  res.status(500).json({ success: false, message: 'Internal server error' });
});

async function start() {
  await connectDB();
  await connectProducer();
  app.listen(PORT, () => logger.info(`Auth Service running`, { port: PORT }));
}

start();
module.exports = app;
