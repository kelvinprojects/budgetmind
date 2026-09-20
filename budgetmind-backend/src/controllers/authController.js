const User = require('../models/User');
const Category = require('../models/Category');
const LoginLog = require('../models/LoginLog');
const { issueJWT, requestContext } = require('../middleware/auth');

exports.register = async (req, res) => {
  const ctx = requestContext(req);
  try {
    const firebaseUid = req.firebaseUid;
    const email = req.userEmail || req.body.email;
    const { phoneNumber, fullName, preferredCurrency, username } = req.body;

    if (!firebaseUid || !email || !phoneNumber || !fullName) {
      return res.status(400).json({ error: 'Missing required fields' });
    }

    const existingUser = await User.findByFirebaseUid(firebaseUid);
    if (existingUser) {
      await LoginLog.record({
        email, scope: 'user', event: 'register', success: false,
        reason: 'already_registered', ...ctx,
      });
      return res.status(409).json({ error: 'User already registered' });
    }

    // Usernames are optional but must be unique when supplied.
    let normalisedUsername = null;
    if (username && String(username).trim()) {
      normalisedUsername = String(username).trim().toLowerCase();
      const clash = await User.findByUsername(normalisedUsername);
      if (clash) {
        return res.status(409).json({ error: 'That username is already taken' });
      }
    }

    const user = await User.create(
      firebaseUid,
      email,
      phoneNumber,
      fullName,
      preferredCurrency || 'KES',
      normalisedUsername
    );

    // Create default categories
    try {
      await Category.createDefaults(user.id);
    } catch (catErr) {
      console.warn('Default category creation warning:', catErr.message);
    }

    const token = issueJWT(user.id, user.firebase_uid);

    await LoginLog.record({
      userId: user.id, email: user.email, scope: 'user',
      event: 'register', success: true, ...ctx,
    });

    res.status(201).json({
      success: true,
      user: User.toPublic(user),
      token,
      message: 'User registered successfully.',
    });
  } catch (error) {
    console.error('Registration error:', error);
    res.status(error.status || 500).json({ error: error.message || 'Registration failed' });
  }
};

exports.login = async (req, res) => {
  const ctx = requestContext(req);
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

      user = await User.create(firebaseUid, email, '0700000000', fullName, 'KES');

      try {
        await Category.createDefaults(user.id);
      } catch (_) {}
    }

    const token = issueJWT(user.id, user.firebase_uid);

    await LoginLog.record({
      userId: user.id, email: user.email, scope: 'user',
      event: 'login', success: true, ...ctx,
    });

    res.json({
      success: true,
      user: User.toPublic(user),
      token,
      // Lets the client decide between the PIN setup and PIN verify screens
      // without an extra round trip.
      requiresPinSetup: !user.pin_hash,
    });
  } catch (error) {
    console.error('Login error:', error);
    await LoginLog.record({
      email: req.userEmail, scope: 'user', event: 'login',
      success: false, reason: error.message, ...ctx,
    });
    res.status(500).json({ error: error.message || 'Login failed' });
  }
};

exports.getCurrentUser = async (req, res) => {
  try {
    const user = await User.findById(req.userId);

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    res.json({ success: true, user: User.toPublic(user) });
  } catch (error) {
    console.error('Get user error:', error);
    res.status(500).json({ error: error.message || 'Failed to fetch user' });
  }
};

// --------------------------------------------------------------- Profile ---

exports.updateProfile = async (req, res) => {
  try {
    const { fullName, username, phoneNumber, email, preferredCurrency, biometricEnabled } = req.body;

    // Map the client's camelCase payload onto our snake_case columns.
    const payload = {};
    if (fullName !== undefined) payload.full_name = fullName;
    if (username !== undefined) payload.username = username;
    if (phoneNumber !== undefined) payload.phone_number = phoneNumber;
    if (email !== undefined) payload.email = email;
    if (preferredCurrency !== undefined) payload.preferred_currency = preferredCurrency;
    if (biometricEnabled !== undefined) payload.biometric_enabled = Boolean(biometricEnabled);

    if (Object.keys(payload).length === 0) {
      return res.status(400).json({ error: 'No editable fields supplied' });
    }

    const updated = await User.update(req.userId, payload);
    if (!updated) {
      return res.status(404).json({ error: 'User not found' });
    }

    res.json({
      success: true,
      user: User.toPublic(updated),
      message: 'Profile updated successfully',
    });
  } catch (error) {
    console.error('Update profile error:', error);
    res.status(error.status || 500).json({ error: error.message || 'Failed to update profile' });
  }
};

// ------------------------------------------------------------------- PIN ---

exports.setupPin = async (req, res) => {
  try {
    const { pin } = req.body;

    if (!/^\d{6}$/.test(String(pin || ''))) {
      return res.status(400).json({ error: 'PIN must be exactly 6 digits' });
    }

    const updated = await User.setPin(req.userId, pin);
    if (!updated) return res.status(404).json({ error: 'User not found' });

    res.json({ success: true, message: 'PIN set successfully', hasPin: true });
  } catch (error) {
    console.error('Setup PIN error:', error);
    res.status(error.status || 500).json({ error: error.message || 'Failed to set PIN' });
  }
};

exports.verifyPin = async (req, res) => {
  const ctx = requestContext(req);
  try {
    const { pin } = req.body;
    const ok = await User.verifyPin(req.userId, pin);

    await LoginLog.record({
      userId: req.userId, scope: 'user', event: 'pin_verify',
      success: ok, reason: ok ? null : 'bad_pin', ...ctx,
    });

    if (!ok) {
      return res.status(401).json({ success: false, error: 'Incorrect PIN' });
    }

    res.json({ success: true, message: 'PIN verified' });
  } catch (error) {
    console.error('Verify PIN error:', error);
    res.status(500).json({ error: error.message || 'Failed to verify PIN' });
  }
};

exports.getPinStatus = async (req, res) => {
  try {
    const user = await User.findById(req.userId);
    if (!user) return res.status(404).json({ error: 'User not found' });

    res.json({
      success: true,
      hasPin: Boolean(user.pin_hash),
      biometricEnabled: Boolean(user.biometric_enabled),
    });
  } catch (error) {
    res.status(500).json({ error: error.message || 'Failed to read PIN status' });
  }
};

// ------------------------------------------------------------------- OTP ---

exports.sendOtp = async (req, res) => {
  try {
    const user = await User.findById(req.userId);
    if (!user) return res.status(404).json({ error: 'User not found' });

    const { code, expiresAt, ttlMinutes } = await User.generateOtp(req.userId);

    // No SMS/email provider is wired up yet. In non-production the code comes
    // back in the response so the flow is testable end to end; in production it
    // is withheld and must be delivered by whichever provider you plug in here.
    const isProduction = process.env.NODE_ENV === 'production';

    res.json({
      success: true,
      message: `Verification code sent. It expires in ${ttlMinutes} minutes.`,
      expiresAt,
      ...(isProduction ? {} : { devCode: code }),
    });

    if (!isProduction) {
      console.log(`[DEV OTP] user=${user.email} code=${code}`);
    }
  } catch (error) {
    console.error('Send OTP error:', error);
    res.status(500).json({ error: error.message || 'Failed to send OTP' });
  }
};

exports.verifyOtp = async (req, res) => {
  const ctx = requestContext(req);
  try {
    const { code } = req.body;
    const ok = await User.verifyOtp(req.userId, code);

    await LoginLog.record({
      userId: req.userId, scope: 'user', event: 'otp_verify',
      success: ok, reason: ok ? null : 'bad_or_expired_otp', ...ctx,
    });

    if (!ok) {
      return res.status(401).json({ success: false, error: 'Invalid or expired code' });
    }

    res.json({ success: true, message: 'Code verified' });
  } catch (error) {
    console.error('Verify OTP error:', error);
    res.status(500).json({ error: error.message || 'Failed to verify code' });
  }
};

/** Clears the PIN after a successful OTP check, so the user can set a new one. */
exports.resetPinWithOtp = async (req, res) => {
  try {
    const { code } = req.body;
    const ok = await User.verifyOtp(req.userId, code);

    if (!ok) {
      return res.status(401).json({ success: false, error: 'Invalid or expired code' });
    }

    await User.clearPin(req.userId);
    res.json({ success: true, message: 'PIN cleared. Please set a new PIN.', hasPin: false });
  } catch (error) {
    console.error('Reset PIN error:', error);
    res.status(500).json({ error: error.message || 'Failed to reset PIN' });
  }
};
