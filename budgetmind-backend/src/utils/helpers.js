module.exports = {
  // Payday calculation utilities
  calculateNextPayday: (rule, referenceDate = new Date()) => {
    const date = new Date(referenceDate);
    
    switch(rule) {
      case 'specific_date':
        // Example: specific_date:15 = 15th of every month
        return date;
      case 'last_friday':
        return getLastFriday(date);
      case 'first_monday':
        return getFirstMonday(date);
      case 'last_working_day':
        return getLastWorkingDay(date);
      case 'weekly':
        return date;
      case 'biweekly':
        return date;
      default:
        return date;
    }
  },

  calculateBudgetCycleDates: (paydayRule, startDate = new Date()) => {
    const start = new Date(startDate);
    const end = new Date(startDate);
    end.setMonth(end.getMonth() + 1);
    return { start, end };
  },

  formatMoney: (amount, currency = 'KES') => {
    const formatter = new Intl.NumberFormat('en-KE', {
      style: 'currency',
      currency: currency,
    });
    return formatter.format(amount);
  },

  getDaysLeft: (endDate) => {
    const now = new Date();
    const end = new Date(endDate);
    return Math.ceil((end - now) / (1000 * 60 * 60 * 24));
  },
};

function getLastFriday(date) {
  const d = new Date(date);
  d.setDate(1);
  d.setMonth(d.getMonth() + 1);
  while (d.getDay() !== 5) {
    d.setDate(d.getDate() - 1);
  }
  return d;
}

function getFirstMonday(date) {
  const d = new Date(date);
  d.setDate(1);
  while (d.getDay() !== 1) {
    d.setDate(d.getDate() + 1);
  }
  return d;
}

function getLastWorkingDay(date) {
  // TODO: integrate Kenya public holiday calendar
  const d = new Date(date);
  d.setMonth(d.getMonth() + 1);
  d.setDate(0);
  while (d.getDay() === 0 || d.getDay() === 6) {
    d.setDate(d.getDate() - 1);
  }
  return d;
}
