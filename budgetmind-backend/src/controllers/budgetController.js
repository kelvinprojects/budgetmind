const BudgetCycle = require('../models/BudgetCycle');
const Transaction = require('../models/Transaction');

exports.setupBudgetCycle = async (req, res) => {
  try {
    const { startDate, endDate, budgetAmount, paydayRule } = req.body;

    if (!startDate || !endDate || !budgetAmount || !paydayRule) {
      return res.status(400).json({ error: 'Missing required fields' });
    }

    if (new Date(startDate) >= new Date(endDate)) {
      return res.status(400).json({ error: 'End date must be after start date' });
    }

    const cycle = await BudgetCycle.create(
      req.userId,
      startDate,
      endDate,
      parseFloat(budgetAmount),
      paydayRule
    );

    res.status(201).json({
      success: true,
      cycle,
      message: 'Budget cycle created successfully',
    });
  } catch (error) {
    console.error('Setup budget cycle error:', error);
    res.status(500).json({ error: 'Failed to create budget cycle' });
  }
};

exports.getCurrentCycle = async (req, res) => {
  try {
    const cycle = await BudgetCycle.findCurrentCycle(req.userId);

    if (!cycle) {
      return res.status(404).json({ error: 'No active budget cycle found' });
    }

    const totalSpent = await BudgetCycle.getTotalSpent(cycle.id, req.userId);
    const totalIncome = await BudgetCycle.getTotalIncome(cycle.id, req.userId);
    const effectiveBudget = cycle.budget_amount + totalIncome;
    const remaining = effectiveBudget - totalSpent;

    const daysTotal = Math.ceil(
      (new Date(cycle.end_date) - new Date(cycle.start_date)) / (1000 * 60 * 60 * 24)
    );
    const daysLeft = Math.max(
      0,
      Math.ceil((new Date(cycle.end_date) - new Date()) / (1000 * 60 * 60 * 24))
    );
    const dailyTarget = remaining > 0 ? remaining / Math.max(daysLeft, 1) : 0;
    const percentageSpent = effectiveBudget > 0 ? (totalSpent / effectiveBudget) * 100 : 0;

    res.json({
      success: true,
      cycle: {
        ...cycle,
        totalSpent,
        totalIncome,
        effectiveBudget,
        remaining,
        percentageSpent,
        daysTotal,
        daysLeft,
        dailyTarget,
      },
    });
  } catch (error) {
    console.error('Get current cycle error:', error);
    res.status(500).json({ error: 'Failed to fetch current cycle' });
  }
};

exports.getCycleAnalytics = async (req, res) => {
  try {
    const { cycleId } = req.params;
    const cycle = await BudgetCycle.findById(cycleId);

    if (!cycle || cycle.user_id !== req.userId) {
      return res.status(404).json({ error: 'Cycle not found' });
    }

    const byCategory = await Transaction.getExpenseAnalyticsByCategory(
      req.userId,
      cycle.start_date,
      cycle.end_date
    );
    const byMindset = await Transaction.getExpenseAnalyticsByMindset(
      req.userId,
      cycle.start_date,
      cycle.end_date
    );
    const totalSpent = await BudgetCycle.getTotalSpent(cycle.id, req.userId);
    const totalIncome = await BudgetCycle.getTotalIncome(cycle.id, req.userId);
    const effectiveBudget = cycle.budget_amount + totalIncome;
    const remaining = effectiveBudget - totalSpent;
    const percentageSpent = effectiveBudget > 0 ? (totalSpent / effectiveBudget) * 100 : 0;

    res.json({
      success: true,
      analytics: {
        cycle,
        totalBudget: cycle.budget_amount,
        totalIncome,
        effectiveBudget,
        totalSpent,
        remaining,
        percentageSpent,
        byCategory,
        byMindset,
      },
    });
  } catch (error) {
    console.error('Get cycle analytics error:', error);
    res.status(500).json({ error: 'Failed to fetch analytics' });
  }
};

exports.getCycles = async (req, res) => {
  try {
    const cycles = await BudgetCycle.findByUserId(req.userId);

    res.json({
      success: true,
      cycles,
    });
  } catch (error) {
    console.error('Get cycles error:', error);
    res.status(500).json({ error: 'Failed to fetch cycles' });
  }
};
