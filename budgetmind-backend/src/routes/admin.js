const express = require('express');
const rateLimit = require('express-rate-limit');
const adminController = require('../controllers/adminController');
const { verifyAdminJWT } = require('../middleware/auth');
const { validate } = require('../middleware/validation');

const router = express.Router();

// Admin login is a high-value target - keep it on a tight leash.
const adminLoginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'Too many admin login attempts, please try again later.' },
});

router.post('/login', adminLoginLimiter, validate('adminLogin'), adminController.adminLogin);

router.get('/me', verifyAdminJWT, adminController.getAdminProfile);
router.get('/stats', verifyAdminJWT, adminController.getAdminStats);
router.get('/users', verifyAdminJWT, adminController.getAllUsers);
router.get('/users/:userId', verifyAdminJWT, adminController.getUserDetail);
router.get('/transactions', verifyAdminJWT, adminController.getAllTransactions);
router.get('/reports', verifyAdminJWT, adminController.getReports);
router.patch(
  '/credentials',
  verifyAdminJWT,
  validate('updateAdminCredentials'),
  adminController.updateAdminCredentials
);

module.exports = router;
