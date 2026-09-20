const express = require('express');
const authController = require('../controllers/authController');
const { verifyFirebaseToken, verifyJWT } = require('../middleware/auth');
const { validate } = require('../middleware/validation');

const router = express.Router();

router.post('/register', verifyFirebaseToken, validate('register'), authController.register);
router.post('/login', verifyFirebaseToken, authController.login);
router.get('/me', verifyJWT, authController.getCurrentUser);

// Profile
router.patch('/profile', verifyJWT, validate('updateProfile'), authController.updateProfile);

// App PIN
router.get('/pin/status', verifyJWT, authController.getPinStatus);
router.post('/pin/setup', verifyJWT, validate('pin'), authController.setupPin);
router.post('/pin/verify', verifyJWT, validate('pin'), authController.verifyPin);
router.post('/pin/reset', verifyJWT, validate('otp'), authController.resetPinWithOtp);

// OTP
router.post('/otp/send', verifyJWT, authController.sendOtp);
router.post('/otp/verify', verifyJWT, validate('otp'), authController.verifyOtp);

module.exports = router;
