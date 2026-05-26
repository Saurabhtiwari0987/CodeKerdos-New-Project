const express = require('express');
const router  = express.Router();
const ctrl    = require('../controllers/product.controller');

router.get   ('/health',        (req, res) => res.json({ success: true, service: 'product-service' }));
router.get   ('/',              ctrl.listProducts);
router.get   ('/:id',           ctrl.getProduct);
router.post  ('/',              ctrl.createProduct);
router.put   ('/:id',           ctrl.updateProduct);
router.delete('/:id',           ctrl.deleteProduct);
router.post  ('/:id/reviews',   ctrl.addReview);

module.exports = router;
