const User = require('../models/User');
const Account = require('../models/Account');
const Category = require('../models/Category');
const BudgetCycle = require('../models/BudgetCycle');
const { issueJWT } = require('../middleware/auth');

exports.register = async (req, res) => {
  try {
    const firebaseUid = req.firebaseUid;
    const email = req.userEmail || req.body.email;
    const { phoneNumber, fullName, preferredCurrency } = req.body;

    if (!firebaseUid || !email || !phoneNumber || !fullName) {
      return res.status(400).json({ error: 'Missing required fields' });
    }

    const existingUser = await User.findByFirebaseUid(firebaseUid);
    if (existingUser) {
      return res.status(409).json({ error: 'User already registered' });
    }

    const user = await User.create(
      firebaseUid,
      email,
      phoneNumber,
      fullName,
      preferredCurrency || 'KES'
    );

    // Create default categories
    try {
      await Category.createDefaults(user.id);
    } catch (catErr) {
      console.warn('Default category creation warning:', catErr.message);
    }

    const token = issueJWT(user.id, user.firebase_uid);

    res.status(201).json({
      success: true,
      user: {
        id: user.id,
        email: user.email,
        fullName: user.full_name,
        phoneNumber: user.phone_number,
        preferredCurrency: user.preferred_currency,
      },
      token,
      message: 'User registered successfully.',
    });
  } catch (error) {
    console.error('Registration error:', error);
    res.status(500).json({ error: error.message || 'Registration failed' });
  }
};

exports.login = async (req, res) => {
  try {
    const firebaseUid = req.firebaseUid;
    const userEmail = req.userEmail;

    if (!firebaseUid) {
      return res.status(400).json({ error: 'Firebase UID required from verified token' });
    }

    let user = await User.findByFirebaseUid(firebaseUid);

    // If user authenticated in Firebase but doesn't exist in MongoDB yet, auto-provision
    if (!user) {
      const email = userEmail || 'user@budgetmind.app';
      const namePart = email.split('@')[0];
      const fullName = namePart.charAt(0).toUpperCase() + namePart.slice(1);
      
      user = await User.create(
        firebaseUid,
        email,
        '0700000000',
        fullName,
        'KES'
      );

      try {
        await Category.createDefaults(user.id);
      } catch (_) {}
    }

    const token = issueJWT(user.id, user.firebase_uid);

    res.json({
      success: true,
      user: {
        id: user.id,
        email: user.email,
        fullName: user.full_name,
        phoneNumber: user.phone_number,
        preferredCurrency: user.preferred_currency,
      },
      token,
    });
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ error: error.message || 'Login failed' });
  }
};

exports.getCurrentUser = async (req, res) => {
  try {
    const user = await User.findById(req.userId);

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    res.json({
      success: true,
      user: {
        id: user.id,
        email: user.email,
        fullName: user.full_name,
        phoneNumber: user.phone_number,
        preferredCurrency: user.preferred_currency,
      },
    });
  } catch (error) {
    console.error('Get user error:', error);
    res.status(500).json({ error: error.message || 'Failed to fetch user' });
  }
};
