const admin = require('firebase-admin');
const jwt = require('jsonwebtoken');

// Initialize Firebase Admin if not already done
if (!admin.apps.length) {
  try {
    admin.initializeApp({
      credential: admin.credential.cert({
        projectId: process.env.FIREBASE_PROJECT_ID,
        privateKey: process.env.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, '\n'),
        clientEmail: process.env.FIREBASE_CLIENT_EMAIL,
      }),
    });
  } catch (err) {
    console.warn('Firebase Admin init warning:', err.message);
  }
}

/** Best-effort client IP, honouring the proxy header Render/Heroku set. */
const clientIp = (req) => {
  const fwd = req.headers['x-forwarded-for'];
  if (fwd) return String(fwd).split(',')[0].trim();
  return req.ip || req.connection?.remoteAddress || null;
};

/** Request metadata bundled for the audit log. */
const requestContext = (req) => ({
  ip: clientIp(req),
  userAgent: req.headers['user-agent'] || null,
});

// Verify Firebase token and issue JWT
const verifyFirebaseToken = async (req, res, next) => {
  const token = req.headers.authorization?.split('Bearer ')[1];

  if (!token) {
    return res.status(401).json({ error: 'No authorization token' });
  }

  try {
    const decodedToken = await admin.auth().verifyIdToken(token);
    req.firebaseUid = decodedToken.uid;
    req.userEmail = decodedToken.email;
    next();
  } catch (error) {
    res.status(401).json({ error: 'Invalid or expired token' });
  }
};

// Verify JWT from our backend
const verifyJWT = (req, res, next) => {
  const token = req.headers.authorization?.split('Bearer ')[1];

  if (!token) {
    return res.status(401).json({ error: 'No authorization token' });
  }

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    // An admin token must not be usable against user data endpoints.
    if (decoded.scope === 'admin') {
      return res.status(403).json({ error: 'Admin tokens cannot access user endpoints' });
    }

    req.userId = decoded.userId;
    req.firebaseUid = decoded.firebaseUid;
    next();
  } catch (error) {
    res.status(401).json({ error: 'Invalid or expired token' });
  }
};

// Verify an admin-scoped JWT for /api/admin routes
const verifyAdminJWT = (req, res, next) => {
  const token = req.headers.authorization?.split('Bearer ')[1];

  if (!token) {
    return res.status(401).json({ error: 'No authorization token' });
  }

  try {
    const decoded = jwt.verify(token, process.env.JWT_SECRET);

    if (decoded.scope !== 'admin') {
      return res.status(403).json({ error: 'Admin privileges required' });
    }

    req.adminId = decoded.adminId;
    req.adminEmail = decoded.email;
    next();
  } catch (error) {
    res.status(401).json({ error: 'Invalid or expired admin token' });
  }
};

// Issue JWT from Firebase credentials
const issueJWT = (userId, firebaseUid) => {
  return jwt.sign(
    { userId, firebaseUid, scope: 'user' },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRY || '7d' }
  );
};

// Issue a short-lived admin JWT
const issueAdminJWT = (adminId, email) => {
  return jwt.sign(
    { adminId, email, scope: 'admin' },
    process.env.JWT_SECRET,
    { expiresIn: process.env.ADMIN_JWT_EXPIRY || '8h' }
  );
};

module.exports = {
  verifyFirebaseToken,
  verifyJWT,
  verifyAdminJWT,
  issueJWT,
  issueAdminJWT,
  requestContext,
  clientIp,
  admin,
};
