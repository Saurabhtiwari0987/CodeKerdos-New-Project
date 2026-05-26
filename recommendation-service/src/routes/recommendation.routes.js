const express = require('express');
const router  = express.Router();
const ctrl    = require('../controllers/recommendation.controller');

router.get ('/health',    (req, res) => res.json({ success: true, service: 'recommendation-service' }));
router.get ('/trending',  ctrl.trending);
router.get ('/',          ctrl.recommend);
router.post('/interact',  ctrl.interact);

module.exports = router;
