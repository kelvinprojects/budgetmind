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
    await Category.createDefaults(user.id);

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
      message: 'User registered successfully. Please complete onboarding.',
    });
  } catch (error) {
    console.error('Registration error:', error);
    res.status(500).json({ error: 'Registration failed' });
  }
};

exports.login = async (req, res) => {
  try {
    const firebaseUid = req.firebaseUid;

    if (!firebaseUid) {
      return res.status(400).json({ error: 'Firebase UID required from verified token' });
    }

    const user = await User.findByFirebaseUid(firebaseUid);

    if (!user) {
      return res.status(404).json({ error: 'User not found. Please register first.' });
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
    res.status(500).json({ error: 'Login failed' });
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
    res.status(500).json({ error: 'Failed to fetch user' });
  }
};
