const jwt = require('jsonwebtoken');
const logger = require('../config/logger');

// Routes that don't require a token
const PUBLIC_ROUTES = [
  { path: '/api/auth/login',    method: 'POST' },
  { path: '/api/auth/register', method: 'POST' },
  { path: '/api/health',        method: 'GET'  },
];

function isPublicRoute(req) {
  return PUBLIC_ROUTES.some(
    r => req.path.startsWith(r.path) && req.method === r.method
  );
}

function authMiddleware(req, res, next) {
  if (isPublicRoute(req)) return next();

  const authHeader = req.headers['authorization'];
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({ success: false, message: 'Missing or invalid Authorization header' });
  }

  const token = authHeader.split(' ')[1];
  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);
    // Forward user info to downstream services via headers
    req.headers['x-user-id']   = decoded.id;
    req.headers['x-user-email'] = decoded.email;
    req.headers['x-user-role']  = decoded.role;
    logger.info('Token validated', { userId: decoded.id, path: req.path });
    next();
  } catch (err) {
    logger.warn('Invalid token', { error: err.message, path: req.path });
    return res.status(401).json({ success: false, message: 'Invalid or expired token' });
  }
}

module.exports = authMiddleware;
