const { createProxyMiddleware } = require('http-proxy-middleware');
const { authLimiter } = require('../middleware/rateLimit');
const logger = require('../config/logger');

function createProxy(target, pathRewrite) {
  return createProxyMiddleware({
    target,
    changeOrigin: true,
    pathRewrite,
    on: {
      error: (err, req, res) => {
        logger.error('Proxy error', { target, path: req.path, error: err.message });
        res.status(502).json({ success: false, message: 'Service temporarily unavailable' });
      },
      proxyReq: (proxyReq, req) => {
        logger.info('Proxying request', { target, method: req.method, path: req.path });
      }
    }
  });
}

function registerRoutes(app) {
  // Health check (no auth)
  app.get('/api/health', (req, res) => {
    res.json({ success: true, service: 'api-gateway', timestamp: new Date().toISOString() });
  });

  // Auth service — stricter rate limit
  app.use(
    '/api/auth',
    authLimiter,
    createProxy(process.env.AUTH_SERVICE_URL, { '^/api/auth': '/api/auth' })
  );

  // User service
  app.use(
    '/api/users',
    createProxy(process.env.USER_SERVICE_URL, { '^/api/users': '/api/users' })
  );

  // Product service
  app.use(
    '/api/products',
    createProxy(process.env.PRODUCT_SERVICE_URL, { '^/api/products': '/api/products' })
  );

  // Order service
  app.use(
    '/api/orders',
    createProxy(process.env.ORDER_SERVICE_URL, { '^/api/orders': '/api/orders' })
  );

  // Recommendation service
  app.use(
    '/api/recommendations',
    createProxy(process.env.RECOMMENDATION_SERVICE_URL, { '^/api/recommendations': '/api/recommendations' })
  );

  // Catch-all 404
  app.use((req, res) => {
    res.status(404).json({ success: false, message: `Route ${req.method} ${req.path} not found` });
  });
}

module.exports = registerRoutes;
