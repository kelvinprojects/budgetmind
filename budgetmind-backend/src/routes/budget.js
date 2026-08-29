const express = require('express');
const budgetController = require('../controllers/budgetController');
const { verifyJWT } = require('../middleware/auth');
const { validate } = require('../middleware/validation');

const router = express.Router();

router.use(verifyJWT);

router.post('/', validate('setupBudgetCycle'), budgetController.setupBudgetCycle);
router.get('/current', budgetController.getCurrentCycle);
router.get('/', budgetController.getCycles);
router.get('/:cycleId/analytics', budgetController.getCycleAnalytics);

module.exports = router;
