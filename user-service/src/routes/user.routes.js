const express = require('express');
const router  = express.Router();
const ctrl    = require('../controllers/user.controller');

router.get   ('/health',       (req, res) => res.json({ success: true, service: 'user-service' }));
router.get   ('/profile',      ctrl.getProfile);
router.put   ('/profile',      ctrl.updateProfile);
router.delete('/profile',      ctrl.deleteProfile);
router.get   ('/',             ctrl.listUsers);
router.get   ('/:userId',      ctrl.getUserById);

module.exports = router;
