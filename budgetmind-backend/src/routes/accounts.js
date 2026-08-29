const express = require('express');
const accountController = require('../controllers/accountController');
const { verifyJWT } = require('../middleware/auth');
const { validate } = require('../middleware/validation');

const router = express.Router();

router.use(verifyJWT);

router.post('/', validate('createAccount'), accountController.createAccount);
router.get('/', accountController.getAccounts);
router.get('/summary', accountController.getAccountSummary);
router.get('/:accountId', accountController.getAccount);
router.patch('/:accountId/balance', validate('adjustAccountBalance'), accountController.adjustBalance);
router.patch('/:accountId/favorite', validate('toggleFavorite'), accountController.toggleFavorite);

module.exports = router;
