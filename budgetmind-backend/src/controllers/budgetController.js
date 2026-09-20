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

    const now = new Date();
    const cycleStart = new Date(cycle.start_date);
    const cycleEnd = new Date(cycle.end_date);

    const totalSpent = await BudgetCycle.getTotalSpent(cycle.id, req.userId);
    const totalIncome = await BudgetCycle.getTotalIncome(cycle.id, req.userId);
    const effectiveBudget = cycle.budget_amount + totalIncome;
    const remaining = effectiveBudget - totalSpent;

    const MS_PER_DAY = 1000 * 60 * 60 * 24;
    const daysTotal = Math.max(1, Math.ceil((cycleEnd - cycleStart) / MS_PER_DAY));

    // Raw remaining days, floored at 0 so a finished cycle never reads negative.
    const rawDaysLeft = Math.max(0, Math.ceil((cycleEnd - now) / MS_PER_DAY));

    // The cycle is still live while `now` sits inside the window, so on the
    // final day we count today itself rather than reporting zero days left.
    const cycleIsLive = now >= cycleStart && now <= cycleEnd;
    const daysLeft = cycleIsLive ? Math.max(1, rawDaysLeft) : rawDaysLeft;

    // Divisor can never be zero: daysLeft is >= 1 whenever the cycle is live,
    // and Math.max guards the closed-cycle case.
    const daysLeftForMath = Math.max(daysLeft, 1);
    const dailyTarget = remaining > 0 ? remaining / daysLeftForMath : 0;

    // Days actually elapsed in the cycle so far, used for the running average.
    const daysElapsed = Math.max(
      1,
      Math.min(daysTotal, Math.ceil((Math.min(now, cycleEnd) - cycleStart) / MS_PER_DAY))
    );

    const dailySpend = await BudgetCycle.getTodaySpend(req.userId, now);

    const weekStart = new Date(Math.max(cycleStart.getTime(), now.getTime() - 7 * MS_PER_DAY));
    const last7DaysSpend = await BudgetCycle.getSpentBetween(req.userId, weekStart, now);
    const weekWindowDays = Math.max(1, Math.ceil((now - weekStart) / MS_PER_DAY));

    const weeklyAverage = last7DaysSpend / weekWindowDays;
    const averageDailySpend = totalSpent / daysElapsed;

    // Capped so the UI never renders a confusing 143% on an overspent cycle;
    // `percentageSpentRaw` keeps the true figure for anyone who needs it.
    const percentageSpentRaw = effectiveBudget > 0 ? (totalSpent / effectiveBudget) * 100 : 0;
    const percentageSpent = Math.min(100, Math.max(0, percentageSpentRaw));

    res.json({
      success: true,
      cycle: {
        ...cycle,
        totalSpent,
        totalIncome,
        effectiveBudget,
        remaining,
        percentageSpent,
        percentageSpentRaw,
        daysTotal,
        daysLeft,
        daysElapsed,
        dailyTarget,
        dailySpend,
        weeklyAverage,
        averageDailySpend,
        isOverBudget: remaining < 0,
        // How much of today's target is still unspent.
        remainingToday: Math.max(0, dailyTarget - dailySpend),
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
