require('dotenv').config();
const express = require('express');
const helmet  = require('helmet');
const cors    = require('cors');
const morgan  = require('morgan');

const authMiddleware           = require('./middleware/auth');
const { defaultLimiter }       = require('./middleware/rateLimit');
const registerRoutes           = require('./routes/index');
const logger                   = require('./config/logger');

const app  = express();
const PORT = process.env.PORT || 3000;

// ── Security headers ──────────────────────────────────────────────
app.use(helmet());
app.use(cors({
  origin: process.env.ALLOWED_ORIGINS?.split(',') || '*',
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'PATCH'],
  allowedHeaders: ['Content-Type', 'Authorization']
}));

// ── Logging ───────────────────────────────────────────────────────
app.use(morgan('combined', {
  stream: { write: (msg) => logger.info(msg.trim()) }
}));

// ── Body parsing ──────────────────────────────────────────────────
app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true }));

// ── Global rate limiter ───────────────────────────────────────────
app.use(defaultLimiter);

// ── JWT validation (skips public routes internally) ───────────────
app.use(authMiddleware);

// ── Routes / proxy ────────────────────────────────────────────────
registerRoutes(app);

// ── Global error handler ──────────────────────────────────────────
app.use((err, req, res, next) => {
  logger.error('Unhandled error', { error: err.message, stack: err.stack });
  res.status(500).json({ success: false, message: 'Internal server error' });
});

app.listen(PORT, () => {
  logger.info(`API Gateway running`, { port: PORT, env: process.env.NODE_ENV });
});

module.exports = app;
