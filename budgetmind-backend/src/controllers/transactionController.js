const Transaction = require('../models/Transaction');
const Account = require('../models/Account');
const BudgetCycle = require('../models/BudgetCycle');
const { getClient } = require('../db');

exports.createTransaction = async (req, res) => {
  try {
    const {
      type,
      amount,
      fromAccountId,
      toAccountId,
      categoryId,
      mindsetTagId,
      merchant,
      description,
      transactionDate,
      confirmOverdraft,
    } = req.body;

    if (!type || amount === undefined) {
      return res.status(400).json({ error: 'Missing required fields: type, amount' });
    }

    const validTypes = ['income', 'expense', 'transfer', 'loan_received', 'loan_repayment'];
    if (!validTypes.includes(type)) {
      return res.status(400).json({ error: 'Invalid transaction type' });
    }

    const parsedAmount = parseFloat(amount);
    if (isNaN(parsedAmount) || parsedAmount <= 0) {
      return res.status(400).json({ error: 'Amount must be a positive number' });
    }

    const fromAccount = fromAccountId ? await Account.findById(fromAccountId) : null;
    const toAccount = toAccountId ? await Account.findById(toAccountId) : null;

    if (type === 'transfer') {
      if (!fromAccountId || !toAccountId) {
        return res.status(400).json({ error: 'Transfer requires both from and to accounts' });
      }
      if (!fromAccount || fromAccount.user_id !== req.userId) {
        return res.status(404).json({ error: 'Source account not found' });
      }
      if (!toAccount || toAccount.user_id !== req.userId) {
        return res.status(404).json({ error: 'Destination account not found' });
      }
    }

    if (type === 'expense' || type === 'loan_repayment') {
      if (!fromAccountId) {
        return res.status(400).json({ error: 'A source account is required for this transaction' });
      }
      if (!fromAccount || fromAccount.user_id !== req.userId) {
        return res.status(404).json({ error: 'Source account not found' });
      }

      // Overdraft check for active budget cycle
      const activeCycle = await BudgetCycle.findCurrentCycle(req.userId);
      if (activeCycle) {
        const currentSpent = await BudgetCycle.getTotalSpent(activeCycle.id, req.userId);
        const currentIncome = await BudgetCycle.getTotalIncome(activeCycle.id, req.userId);
        const availableBudget = activeCycle.budget_amount + currentIncome;
        const projectedSpent = currentSpent + parsedAmount;

        if (projectedSpent > availableBudget && !confirmOverdraft) {
          const overBy = projectedSpent - availableBudget;
          return res.status(409).json({
            error: 'Budget overdraft warning',
            requiresConfirmation: true,
            overBy: parseFloat(overBy.toFixed(2)),
            currentSpent,
            budgetAmount: activeCycle.budget_amount,
            availableBudget,
            projectedSpent,
            message: `This transaction will put you KES ${overBy.toFixed(2)} over budget. Continue?`,
          });
        }
      }
    }

    if (type === 'income' || type === 'loan_received') {
      if (!toAccountId) {
        return res.status(400).json({ error: 'A destination account is required for this transaction' });
      }
      if (!toAccount || toAccount.user_id !== req.userId) {
        return res.status(404).json({ error: 'Destination account not found' });
      }
    }

    await require('../db').getDb();
    const client = getClient();
    let session = null;
    if (client && typeof client.startSession === 'function') {
      try {
        session = client.startSession();
      } catch (e) {}
    }

    const opts = session ? { session } : {};

    const executeCreate = async (options) => {
      const transaction = await Transaction.create(
        {
          userId: req.userId,
          type,
          amount: parsedAmount,
          fromAccountId,
          toAccountId,
          categoryId,
          mindsetTagId,
          merchant,
          description,
          transactionDate: transactionDate || new Date(),
          status: 'confirmed',
        },
        options
      );

      if (fromAccountId) {
        await Account.adjustBalance(fromAccountId, -parsedAmount, options);
      }
      if (toAccountId) {
        await Account.adjustBalance(toAccountId, parsedAmount, options);
      }

      return transaction;
    };

    let result;
    if (session) {
      try {
        await session.withTransaction(async () => {
          result = await executeCreate(opts);
        });
      } finally {
        await session.endSession();
      }
    } else {
      result = await executeCreate({});
    }

    res.status(201).json({
      success: true,
      transaction: result,
    });
  } catch (error) {
    console.error('Create transaction error:', error);
    res.status(500).json({ error: 'Failed to create transaction' });
  }
};

exports.getTransactions = async (req, res) => {
  try {
    const { limit = 100, offset = 0 } = req.query;
    const transactions = await Transaction.findByUserId(
      req.userId,
      parseInt(limit, 10),
      parseInt(offset, 10)
    );

    res.json({
      success: true,
      transactions,
    });
  } catch (error) {
    console.error('Get transactions error:', error);
    res.status(500).json({ error: 'Failed to fetch transactions' });
  }
};

exports.getTransactionsByDateRange = async (req, res) => {
  try {
    const { startDate, endDate } = req.query;

    if (!startDate || !endDate) {
      return res.status(400).json({ error: 'startDate and endDate required' });
    }

    const transactions = await Transaction.findByDateRange(
      req.userId,
      startDate,
      endDate
    );

    res.json({
      success: true,
      transactions,
    });
  } catch (error) {
    console.error('Get transactions by date error:', error);
    res.status(500).json({ error: 'Failed to fetch transactions' });
  }
};

exports.updateTransactionStatus = async (req, res) => {
  try {
    const { transactionId } = req.params;
    const { status } = req.body;

    const validStatuses = ['pending', 'confirmed'];
    if (!validStatuses.includes(status)) {
      return res.status(400).json({ error: 'Invalid status' });
    }

    const transaction = await Transaction.findById(transactionId);
    if (!transaction || transaction.user_id !== req.userId) {
      return res.status(404).json({ error: 'Transaction not found' });
    }

    await require('../db').getDb();
    const client = getClient();
    let session = null;
    if (client && typeof client.startSession === 'function') {
      try {
        session = client.startSession();
      } catch (e) {}
    }

    const opts = session ? { session } : {};

    const executeUpdate = async (options) => {
      const updatedTransaction = await Transaction.updateStatus(transactionId, status, options);

      // If status changed to confirmed, adjust balances based on transaction type
      if (status === 'confirmed' && transaction.status === 'pending') {
        if (transaction.from_account_id) {
          await Account.adjustBalance(transaction.from_account_id, -transaction.amount, options);
        }
        if (transaction.to_account_id) {
          await Account.adjustBalance(transaction.to_account_id, transaction.amount, options);
        }
      } else if (status === 'pending' && transaction.status === 'confirmed') {
        // Revert if moving back to pending
        if (transaction.from_account_id) {
          await Account.adjustBalance(transaction.from_account_id, transaction.amount, options);
        }
        if (transaction.to_account_id) {
          await Account.adjustBalance(transaction.to_account_id, -transaction.amount, options);
        }
      }

      return updatedTransaction;
    };

    let updated;
    if (session) {
      try {
        await session.withTransaction(async () => {
          updated = await executeUpdate(opts);
        });
      } finally {
        await session.endSession();
      }
    } else {
      updated = await executeUpdate({});
    }

    res.json({
      success: true,
      transaction: updated,
    });
  } catch (error) {
    console.error('Update transaction status error:', error);
    res.status(500).json({ error: 'Failed to update transaction' });
  }
};
