const express = require('express');
const router  = express.Router();
const ctrl    = require('../controllers/order.controller');

router.get   ('/health',        (req, res) => res.json({ success: true, service: 'order-service' }));
router.get   ('/stats',         ctrl.getStats);
router.get   ('/',              ctrl.listOrders);
router.get   ('/:id',           ctrl.getOrder);
router.post  ('/',              ctrl.createOrder);
router.patch ('/:id/cancel',    ctrl.cancelOrder);

module.exports = router;
