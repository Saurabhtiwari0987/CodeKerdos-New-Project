const express  = require('express');
const router   = express.Router();
const ctrl     = require('../controllers/auth.controller');
const { validate, registerSchema, loginSchema, refreshSchema } = require('../middleware/validation');

// Public
router.post('/register', validate(registerSchema), ctrl.register);
router.post('/login',    validate(loginSchema),    ctrl.login);
router.post('/refresh',  validate(refreshSchema),  ctrl.refresh);
router.get ('/validate',                           ctrl.validate);

// Protected (token forwarded by Gateway via x-user-id header)
router.post('/logout', ctrl.logout);
router.get ('/me',     ctrl.me);

// Health
router.get('/health', (req, res) => {
  res.json({ success: true, service: 'auth-service', timestamp: new Date().toISOString() });
});

module.exports = router;
