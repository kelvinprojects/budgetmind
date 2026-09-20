const Joi = require('joi');

const schemas = {
  register: Joi.object({
    fullName: Joi.string().trim().min(2).max(100).required(),
    phoneNumber: Joi.string().trim().min(5).max(30).required(),
    preferredCurrency: Joi.string().trim().uppercase().default('KES'),
    email: Joi.string().email().optional(),
    username: Joi.string()
      .trim()
      .lowercase()
      .pattern(/^[a-z0-9_.]+$/)
      .min(3)
      .max(30)
      .allow('', null)
      .optional()
      .messages({
        'string.pattern.base':
          'Username may only contain lowercase letters, numbers, underscores and dots',
      }),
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

  updateProfile: Joi.object({
    fullName: Joi.string().trim().min(2).max(100).optional(),
    username: Joi.string()
      .trim()
      .lowercase()
      .pattern(/^[a-z0-9_.]+$/)
      .min(3)
      .max(30)
      .allow('', null)
      .optional()
      .messages({
        'string.pattern.base':
          'Username may only contain lowercase letters, numbers, underscores and dots',
      }),
    phoneNumber: Joi.string().trim().min(5).max(30).optional(),
    email: Joi.string().email().trim().lowercase().optional(),
    preferredCurrency: Joi.string().trim().uppercase().min(2).max(5).optional(),
    biometricEnabled: Joi.boolean().optional(),
  }).min(1),

  pin: Joi.object({
    pin: Joi.string()
      .pattern(/^\d{6}$/)
      .required()
      .messages({ 'string.pattern.base': 'PIN must be exactly 6 digits' }),
  }),

  otp: Joi.object({
    code: Joi.string()
      .pattern(/^\d{4,8}$/)
      .required()
      .messages({ 'string.pattern.base': 'Code must be 4-8 digits' }),
  }),

  adminLogin: Joi.object({
    email: Joi.string().email().trim().lowercase().required(),
    password: Joi.string().min(1).max(200).required(),
    otp: Joi.string()
      .pattern(/^\d{4,8}$/)
      .required()
      .messages({ 'string.pattern.base': 'OTP must be 4-8 digits' }),
  }),

  updateAdminCredentials: Joi.object({
    email: Joi.string().email().trim().lowercase().optional(),
    password: Joi.string().min(4).max(200).optional(),
    otp: Joi.string()
      .pattern(/^\d{4,8}$/)
      .optional()
      .messages({ 'string.pattern.base': 'OTP must be 4-8 digits' }),
  }).min(1),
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
