const express = require('express');
const authController = require('../controllers/authController');
const { verifyFirebaseToken, verifyJWT } = require('../middleware/auth');
const { validate } = require('../middleware/validation');

const router = express.Router();

router.post('/register', verifyFirebaseToken, validate('register'), authController.register);
router.post('/login', verifyFirebaseToken, authController.login);
router.get('/me', verifyJWT, authController.getCurrentUser);

module.exports = router;
