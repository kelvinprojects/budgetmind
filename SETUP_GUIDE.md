# BudgetMind — Complete Setup Guide

Comprehensive guide for setting up and running BudgetMind (Backend + Frontend) for the Kenyan market.

## Project Overview

**BudgetMind** is a personal finance app that treats money realistically in an M-Pesa-driven economy:
- Cash withdrawals are **transfers**, not expenses
- Only real spending counts toward budgets
- Automated detection of transactions (Android) with honest manual entry (iOS)
- Financial intentions and behavioral insights

## Architecture

```
┌─────────────────────────────────────────────────────┐
│           Flutter Mobile App (iOS/Android)          │
│  - Authentication (Firebase)                        │
│  - Account & Transaction Management                 │
│  - Budget Tracking & Analytics                      │
│  - Design System (Dark Mode, Glassmorphism)        │
└──────────────────────┬──────────────────────────────┘
                       │ HTTPS
                       ↓
┌─────────────────────────────────────────────────────┐
│        Node.js/Express Backend API (Port 3000)      │
│  - JWT Authentication                              │
│  - RESTful Endpoints for all operations             │
│  - M-Pesa Daraja integration (Phase 2)              │
│  - Transaction reconciliation engine                │
└──────────────────────┬──────────────────────────────┘
                       │
                       ↓
┌─────────────────────────────────────────────────────┐
│       MongoDB Database (Financial Ledger)           │
│  - Accounts, Transactions, Categories               │
│  - Budget Cycles, Financial Intentions              │
│  - Recurring Templates                              │
└─────────────────────────────────────────────────────┘
```

## Backend Setup (Node.js + MongoDB)

### Prerequisites
- Node.js 18+
- MongoDB 5+
- Npm or Yarn

### Step 1: Install Dependencies

```bash
cd budgetmind-backend
npm install
```

### Step 2: Setup MongoDB

```bash
# Create or ensure MongoDB is running locally
mongod --dbpath /usr/local/var/mongodb
```

### Step 3: Environment Configuration

Copy `.env.example` to `.env` and fill in your values:

```bash
cp .env.example .env
```

**Edit `.env`:**
```
DATABASE_URL=mongodb://localhost:27017/budgetmind_db
NODE_ENV=development
PORT=3000

# Firebase Admin SDK
FIREBASE_PROJECT_ID=your-firebase-project-id
FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
FIREBASE_CLIENT_EMAIL=firebase-adminsdk-xxxxx@your-project.iam.gserviceaccount.com

# JWT
JWT_SECRET=your-super-secret-jwt-key-change-this
JWT_EXPIRY=7d

# M-Pesa Daraja (Sandbox for now)
MPESA_CONSUMER_KEY=your-consumer-key
MPESA_CONSUMER_SECRET=your-consumer-secret
MPESA_BUSINESS_SHORT_CODE=your-short-code
MPESA_LIPA_NA_MPESA_SERVER_URL=https://sandbox.safaricom.co.ke
```

**Where to get Firebase credentials:**
1. Go to [Firebase Console](https://console.firebase.google.com)
2. Create a new project
3. Go to Project Settings → Service Accounts
4. Generate new private key (JSON)
5. Copy `project_id`, `private_key`, and `client_email` to `.env`

### Step 4: Database Setup

Collections are automatically created by MongoDB when documents are inserted.
No explicit migrations command is needed.

### Step 5: Start Backend Server

```bash
# Development (with auto-reload)
npm run dev

# Production
npm start
```

Backend should start on `http://localhost:3000`

**Verify with health check:**
```bash
curl http://localhost:3000/api/health
# Response: {"status":"ok","timestamp":"2026-07-30T..."}
```

## Frontend Setup (Flutter)

### Prerequisites
- Flutter 3.0+ ([Install Flutter](https://flutter.dev/docs/get-started/install))
- Dart 3.0+
- Android Studio / Xcode (for emulators)
- A Firebase project (same one as backend)

### Step 1: Get a Flutter Environment

```bash
# Check Flutter installation
flutter --version

# If not installed, install git and run:
# git clone https://github.com/flutter/flutter.git -b stable
# export PATH="$PATH:`pwd`/flutter/bin"
```

### Step 2: Install Dependencies

```bash
cd budgetmind-frontend
flutter pub get
```

### Step 3: Configure Firebase for Android/iOS

```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# Configure Firebase (follow prompts to select your Firebase project)
flutterfire configure
```

This generates `lib/firebase_options.dart` with your Firebase credentials.

### Step 4: Update Backend URL

Edit `lib/config/constants.dart`:

```dart
class ApiConfig {
  static const String baseUrl = 'http://localhost:3000/api';
  // For Android emulator use: 'http://10.0.2.2:3000/api'
  // For iOS simulator check: 'http://localhost:3000/api'
}
```

### Step 5: Start the App

**For Android:**
```bash
flutter run
```

**For iOS:**
```bash
flutter run -d ios
```

**For specific device/emulator:**
```bash
flutter devices  # List available devices
flutter run -d <device-id>
```

## Complete User Flow

### 1. First-Time User (Registration)

```mermaid
flowchart LR
    A["Register Screen"] -->|Email + Password| B["Firebase Auth\nSignUp"]
    B -->|ID Token| C["Backend\n/auth/register"]
    C -->|User Created| D["JWT Token\nSaved"]
    D --> E["Onboarding Flow"]
```

**Steps:**
1. User enters: Full Name, Email, Phone, Password
2. Firebase creates account
3. App exchanges ID token for JWT
4. JWT stored in SharedPreferences
5. Navigate to Onboarding

### 2. Onboarding (Account & Budget Setup)

```
Step 1: Add Accounts
┌─────────────────────┐
│ M-Pesa  | KES 10,000│
│ Bank    | KES 25,000│
│ Cash    | KES 5,000 │
└─────────────────────┘
         ↓
Step 2: Budget Setup
┌─────────────────────┐
│ Monthly: KES 50,000 │
│ Payday: Monthly (1st)
└─────────────────────┘
         ↓
    → Dashboard
```

**Backend calls:**
- `POST /api/accounts` (once per account, with starting balance)
- `POST /api/budget` (once per cycle)

### 3. Daily Usage

```
Add Expense
    ↓
POST /api/transactions
    ↓
Balance Recalculated
    ↓
Budget Updated
    ↓
Dashboard Refreshed
```

## Key Data Flows

### Recording a Cash Withdrawal (Transfer)

```
User Action: "Withdraw KSh 5,000 from M-Pesa to Cash"
   ↓
POST /api/transactions
  {
    "type": "transfer",
    "amount": 5000,
    "fromAccountId": "<mpesa-id>",
    "toAccountId": "<cash-id>"
  }
   ↓
Backend:
  - Decreases M-Pesa by 5,000
  - Increases Cash by 5,000
  - Does NOT affect budget
   ↓
Result: Money moved, budget intact
```

### Recording an Expense

```
User Action: "Spent KSh 200 on lunch at Java House"
   ↓
POST /api/transactions
  {
    "type": "expense",
    "amount": 200,
    "toAccountId": "<cash-id>",
    "categoryId": "<food-id>"
  }
   ↓
Backend:
  - Decreases Cash by 200
  - Creates expense transaction
  - Deducts from budget
   ↓
Result: Budget reduced, expense tracked
```

### Transfer to Savings

```
User Action: "Save KSh 1,000 this month"
   ↓
POST /api/transactions
  {
    "type": "transfer",
    "amount": 1000,
    "fromAccountId": "<bank-id>",
    "toAccountId": "<savings-id>"
  }
   ↓
Backend:
  - Bank balance -1,000
  - Savings balance +1,000
  - No budget impact (transfer, not expense)
   ↓
Result: Savings tracked separately, budget untouched
```

## Testing the Setup

### Backend API Testing

```bash
# Test health endpoint
curl http://localhost:3000/api/health

# Register user (get Firebase ID token first)
curl -X POST http://localhost:3000/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{
    "firebaseUid": "test-uid-123",
    "email": "test@example.com",
    "phoneNumber": "+254712345678",
    "fullName": "Test User"
  }'

# Get JWT and use for subsequent calls
# Add Authorization: Bearer <jwt-token> header
```

### Frontend Testing

1. **Splash Screen** - Should show, then redirect to Login (no token) or Home (has token)
2. **Register** - Create new account, verify Firebase integration
3. **Login** - Sign in with created account
4. **Onboarding** - Add 2-3 test accounts with starting balances
5. **Dashboard** - View accounts and balances
6. **Add Transaction** - Create expense, verify balance updates
7. **Add Transfer** - Move money between accounts, verify budget unchanged

## Troubleshooting

### Backend Issues

| Issue | Solution |
|-------|----------|
| "Database connection refused" | Verify MongoDB is running: `mongosh` |
| "Cannot find module" | Run `npm install` and verify node_modules folder |
| "PORT 3000 already in use" | Change PORT in `.env` or kill process: `lsof -ti:3000 \| xargs kill -9` |
| "Firebase ADC error" | Check Firebase credentials in `.env`, regenerate if needed |

### Frontend Issues

| Issue | Solution |
|-------|----------|
| "Cannot connect to backend" | Verify backend is running, check API base URL in constants.dart |
| "Firebase initialization failed" | Run `flutterfire configure` again |
| "Flutter: command not found" | Add Flutter to PATH: `export PATH="$PATH:path/to/flutter/bin"` |
| "Pod install failed" | For iOS: `cd ios && pod deintegrate && pod install && cd ..` |

### Common Errors

```
Error: "401 Unauthorized"
→ Token expired or invalid. User must re-login.

Error: "404 Not Found"
→ Endpoint doesn't exist. Check API route and URL.

Error: "500 Internal Server Error"
→ Backend bug. Check server logs for details.

Error: "Connection refused"
→ Backend not running. Start with: npm run dev
```

## Security Checklist

Before production deployment:

- [ ] Remove `.env` file from version control (use `.env.example` instead)
- [ ] Change JWT_SECRET to a strong, random value
- [ ] Enable HTTPS for API calls
- [ ] Set up Firebase security rules (Firestore/Realtime DB if used)
- [ ] Register with ODPC (Kenya Data Protection Officer)
- [ ] Publish privacy policy and terms of service
- [ ] Implement rate limiting on API
- [ ] Enable database backups
- [ ] Use production Firebase config, not emulator
- [ ] Implement biometric unlock for sensitive screens

## Database Schema Diagram

```
Users
  ├─ Accounts (M-Pesa, Bank, Cash, Savings, Investment)
  ├─ Transactions (Income, Expense, Transfer, Loan)
  │  ├─ Category (Food, Transport, etc.)
  │  └─ Mindset Tag (Need, Impulse, etc.)
  ├─ Budget Cycles (Monthly periods)
  │  └─ Financial Intentions (Goals)
  ├─ Recurring Templates (Bill reminders)
  └─ Categories (Default + Custom)
```

All linked via foreign keys for data integrity.

## API Endpoints Summary

### Authentication
- `POST /auth/register` - Create account
- `POST /auth/login` - Sign in
- `GET /auth/me` - Current user

### Accounts
- `POST /accounts` - Create account
- `GET /accounts` - List accounts
- `PUT /accounts/:id` - Update account
- `PATCH /accounts/:id/balance` - Adjust balance

### Transactions
- `POST /transactions` - Create transaction
- `GET /transactions` - List transactions
- `GET /transactions/range` - By date range
- `PATCH /transactions/:id/status` - Update status

### Budget
- `POST /budget` - Create cycle
- `GET /budget/current` - Active cycle
- `GET /budget/:id/analytics` - Analytics

### Categories
- `GET /categories` - List categories
- `POST /categories` - Create custom

See backend README for full documentation.

## Next Steps

1. **Phase 2**: Add M-Pesa payment integration (STK Push via Daraja)
2. **Phase 3**: Implement Android transaction detection (NotificationListenerService)
3. **Phase 4**: Add AI-powered insights and coaching

## Getting Help

- **Flutter Docs**: https://flutter.dev/docs
- **Firebase Docs**: https://firebase.google.com/docs
- **Node.js Docs**: https://nodejs.org/docs
- **MongoDB Docs**: https://www.mongodb.com/docs

## License

Proprietary - BudgetMind Inc.

Built with ❤️ for the Kenyan market.
