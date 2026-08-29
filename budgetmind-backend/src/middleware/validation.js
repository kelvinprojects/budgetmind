const Joi = require('joi');

const schemas = {
  register: Joi.object({
    fullName: Joi.string().trim().min(2).max(100).required(),
    phoneNumber: Joi.string().trim().min(5).max(30).required(),
    preferredCurrency: Joi.string().trim().uppercase().default('KES'),
    email: Joi.string().email().optional(),
  }),

  createAccount: Joi.object({
    name: Joi.string().trim().min(1).max(100).required(),
    type: Joi.string()
      .valid('mpesa', 'bank', 'cash', 'savings', 'sacco', 'investment', 'business', 'other')
      .required(),
    startingBalance: Joi.number().required(),
    isFavorite: Joi.boolean().optional(),
  }),

  toggleFavorite: Joi.object({
    isFavorite: Joi.boolean().required(),
  }),

  adjustAccountBalance: Joi.object({
    newBalance: Joi.number().required(),
    reason: Joi.string().allow('', null).optional(),
  }),

  createTransaction: Joi.object({
    type: Joi.string()
      .valid('income', 'expense', 'transfer', 'loan_received', 'loan_repayment')
      .required(),
    amount: Joi.number().positive().required(),
    fromAccountId: Joi.string().allow('', null).optional(),
    toAccountId: Joi.string().allow('', null).optional(),
    categoryId: Joi.string().allow('', null).optional(),
    mindsetTagId: Joi.string().allow('', null).optional(),
    merchant: Joi.string().allow('', null).optional(),
    description: Joi.string().allow('', null).optional(),
    transactionDate: Joi.date().iso().optional(),
    confirmOverdraft: Joi.boolean().optional(),
  }),

  setupBudgetCycle: Joi.object({
    startDate: Joi.date().iso().required(),
    endDate: Joi.date().iso().greater(Joi.ref('startDate')).required(),
    budgetAmount: Joi.number().positive().required(),
    paydayRule: Joi.string().required(),
  }),

  createCategory: Joi.object({
    name: Joi.string().trim().min(1).max(100).required(),
  }),
};

const validate = (schemaName) => {
  return (req, res, next) => {
    const schema = schemas[schemaName];
    if (!schema) {
      return next();
    }

    const { error, value } = schema.validate(req.body, {
      abortEarly: false,
      stripUnknown: true,
    });

    if (error) {
      const details = error.details.map((d) => d.message).join(', ');
      return res.status(400).json({
        error: `Validation error: ${details}`,
        details: error.details,
      });
    }

    req.body = value;
    next();
  };
};

module.exports = {
  schemas,
  validate,
};
