const express = require('express');
const transactionController = require('../controllers/transactionController');
const { verifyJWT } = require('../middleware/auth');
const { validate } = require('../middleware/validation');

const router = express.Router();

router.use(verifyJWT);

router.post('/', validate('createTransaction'), transactionController.createTransaction);
router.get('/', transactionController.getTransactions);
router.get('/range', transactionController.getTransactionsByDateRange);
router.patch('/:transactionId/status', transactionController.updateTransactionStatus);

module.exports = router;
