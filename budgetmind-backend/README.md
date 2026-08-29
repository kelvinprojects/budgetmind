# BudgetMind Backend

Personal finance API for the Kenyan market - built with Node.js, Express, and PostgreSQL.

## Setup

### 1. Prerequisites
- Node.js 18+
- PostgreSQL 13+
- Firebase project for authentication

### 2. Environment Setup

Copy `.env.example` to `.env` and fill in your credentials:

```bash
cp .env.example .env
```

**Required environment variables:**
- `DATABASE_URL` - PostgreSQL connection string
- `FIREBASE_PROJECT_ID`, `FIREBASE_PRIVATE_KEY`, `FIREBASE_CLIENT_EMAIL` - Firebase Admin SDK
- `JWT_SECRET` - Secret key for JWT signing
- `MPESA_CONSUMER_KEY`, `MPESA_CONSUMER_SECRET` - M-Pesa Daraja API sandbox credentials

### 3. Install Dependencies

```bash
npm install
```

### 4. Initialize Database

Create PostgreSQL database:
```bash
createdb budgetmind_db
```

Run migrations:
```bash
npm run migrate
```

### 5. Start Development Server

```bash
npm run dev
```

Server will run on `http://localhost:3000`

## Architecture

### Data Model

The core data model follows a relational structure designed for financial ledger accuracy:

```
Users
  ├─ Accounts (M-Pesa, Bank, Cash, Savings, Investment, Business)
  ├─ Budget Cycles (Monthly periods with budgets)
  ├─ Transactions (Income, Expense, Transfer, Loan)
  ├─ Categories (Expense buckets, user-customizable)
  ├─ Mindset Tags (Behavioral spending labels)
  ├─ Financial Intentions (Goals tied to budget cycles)
  └─ Recurring Templates (Bill reminders, subscription templates)
```

### Key Design Decisions

1. **Account Balance Calculation**: Balances are derived from the transaction ledger daily and seeded with starting balances at onboarding. This ensures every derived balance is correct and supports manual reconciliation.

2. **Transaction Status**: Every transaction is `pending` or `confirmed`. Pending transactions don't affect budgets until reconciled.

3. **Transfers Don't Budget**: When money moves between accounts (cash withdrawal, savings deposit), it's a `transfer` transaction that never touches the budget. Only `expense` transactions count against the budget.

4. **On-Device Parsing**: Detection events store only structured fields (amount, merchant, date, source, type) — raw message text never reaches the backend.

## API Endpoints

### Authentication
- `POST /api/auth/register` - Register new user
- `POST /api/auth/login` - Login by Firebase UID
- `GET /api/auth/me` - Get current user profile

### Accounts
- `POST /api/accounts` - Create account with starting balance
- `GET /api/accounts` - List user's accounts
- `GET /api/accounts/:accountId` - Get account details
- `PATCH /api/accounts/:accountId/balance` - Adjust account balance (reconciliation)

### Transactions
- `POST /api/transactions` - Create transaction (income, expense, transfer)
- `GET /api/transactions` - List transactions with pagination
- `GET /api/transactions/range` - Get transactions by date range
- `PATCH /api/transactions/:transactionId/status` - Update status (pending→confirmed)

### Budget Cycles
- `POST /api/budget` - Create new budget cycle
- `GET /api/budget/current` - Get active cycle with spending summary
- `GET /api/budget` - List all cycles
- `GET /api/budget/:cycleId/analytics` - Get detailed cycle analytics

### Categories
- `GET /api/categories` - List categories
- `POST /api/categories` - Create custom category

## Transaction Flow Examples

### Manual Expense Entry
1. User enters expense in app
2. App calls `POST /api/transactions` with status `confirmed`
3. Expense is immediately deducted from account balance and counted against budget

### M-Pesa Payment (STK Push)
1. User initiates payment from app, amount and merchant pre-entered
2. App calls M-Pesa STK Push via Daraja API
3. User completes payment on their phone
4. Daraja server callback confirms amount and status
5. App creates transaction with status `confirmed` immediately
6. Account balance updates, budget is deducted

### Cash Withdrawal
1. User records withdrawal as a Transfer: M-Pesa → Cash Wallet
2. M-Pesa balance decreases, Cash Wallet increases
3. No budget impact (it's a transfer, not an expense)
4. When cash is later spent, that expense is tracked separately

## Money Math

### Budget Remaining
```
Remaining = Budget Amount - Total Confirmed Expenses
Daily Target = Remaining / Days Left
```

### Account Balance Derivation
```
Current Balance = Starting Balance + Confirmed Income - Confirmed Expenses + Transfers In - Transfers Out
```

## Phase 1 (MVP) Completion Checklist

- [x] User registration with Firebase auth
- [x] JWT token issuance and verification
- [x] Account/Wallet system with starting balances
- [x] Transaction ledger (Income, Expense, Transfer)
- [x] Budget cycle management
- [x] Category management with defaults
- [x] Dashboard data (spending summary, analytics)
- [x] Manual reconciliation/balance adjustment
- [ ] Frontend Flutter app
- [ ] Payment integration (Phase 2)
- [ ] Passive detection (Phase 3)

## Testing

Key areas for test coverage (add `npm test` when test suite is ready):

1. **Account Balance Math** - Ensure balances derive correctly from transactions
2. **Transfer Logic** - Transfers do not affect budgets
3. **Pending/Confirmed** - Only confirmed increase budget spending
4. **Reconciliation** - Manual balance adjustments don't corrupt history

## Security & Compliance

- All credentials (Firebase, M-Pesa, database) via environment variables
- No financial data in logs
- Firebase ID token verified before JWT issuance
- JWT tokens short-lived (default 7 days)
- ODPC registration required before production (§5 of PRD)
- On-device parsing for detection — raw notification text never transmitted

## Future Work (Phases 2-4)

- **Phase 2**: M-Pesa STK Push integration, Airtel Money OAuth, pending/confirmed reconciliation
- **Phase 3**: Android NotificationListenerService detection, on-device parsing, learning-based categorization
- **Phase 4**: Mindset insights, financial intention tracking, AI coaching, savings challenges
