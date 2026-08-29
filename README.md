<<<<<<< HEAD
# BudgetMind — Personal Finance for Kenya

<div align="center">

**💰 Smart budgeting for an M-Pesa economy**

[![Node.js](https://img.shields.io/badge/node.js-18+-green)](https://nodejs.org)
[![Flutter](https://img.shields.io/badge/flutter-3.0+-blue)](https://flutter.dev)
[![MongoDB](https://img.shields.io/badge/mongodb-5+-47A248)](https://mongodb.com)
[![Firebase](https://img.shields.io/badge/firebase-authentication-ffca28)](https://firebase.google.com)
[![License](https://img.shields.io/badge/license-proprietary-red)]()

</div>

## 🎯 Vision

BudgetMind is built for the reality of personal finance in Kenya. Unlike mainstream budgeting apps that treat a cash withdrawal as an expense, BudgetMind understands that money doesn't disappear when it changes pockets — it **transfers** between accounts.

**The core insight:** A KSh 5,000 M-Pesa withdrawal to cash is a transfer, not an expense. Your budget shouldn't tank until you actually spend the cash.

## 🚀 What's Included (Phase 1 MVP)

### Backend (Node.js + Express + MongoDB)
- User authentication via Firebase
- Account management (M-Pesa, Bank, Cash, Savings, Investment, Business)
- Complete transaction ledger (Income, Expense, Transfer, Loan)
- Budget cycle management with monthly budgeting
- Category and mindset tag system
- Robust account balance derivation and reconciliation
- RESTful API with JWT token verification

### Frontend (Flutter)
- Beautiful, dark-first interface (emerald brand color)
- Firebase authentication integration
- Account creation with starting balances
- Manual transaction entry (all types)
- Budget setup and cycle management
- Interactive dashboard with real-time balance updates
- Design system implementation (glassmorphism, animations)

## 📁 Project Structure

```
budgetmind/
├── budgetmind-backend/           # Node.js API server
│   ├── src/
│   │   ├── migrations/           # Database setup scripts
│   │   ├── models/               # Data models
│   │   ├── controllers/          # Business logic
│   │   ├── routes/               # API endpoints
│   │   ├── middleware/           # Auth, error handling
│   │   └── utils/                # Helpers
│   ├── package.json
│   ├── .env.example
│   └── README.md
│
├── budgetmind-frontend/          # Flutter mobile app
│   ├── lib/
│   │   ├── main.dart             # App entry
│   │   ├── theme/                # Design system
│   │   ├── models/               # Data models (mirrors backend)
│   │   ├── services/             # API & Auth services
│   │   ├── providers/            # State management (Provider)
│   │   ├── screens/              # UI screens
│   │   └── widgets/              # Reusable components
│   ├── pubspec.yaml
│   └── README.md
│
├── budgetmind-prd-v2.md          # Complete product spec
├── budgetmind-design-system.md   # Visual language & theme
├── budgetmind-build-prompt.md    # Development guide
├── SETUP_GUIDE.md                # Complete setup instructions
└── README.md                     # This file
```

## ⚡ Quick Start

### Prerequisites
- Node.js 18+
- MongoDB 5+
- Flutter 3.0+
- Firebase project

### Backend (5 minutes)

```bash
cd budgetmind-backend
npm install
cp .env.example .env
# Edit .env with your credentials and database URL
# Edit .env with your credentials and database URL
npm run dev
```

Backend runs on `http://localhost:3000`

### Frontend (5 minutes)

```bash
cd budgetmind-frontend
flutter pub get
flutterfire configure
flutter run
```

**For complete setup with all details:**  
→ See [SETUP_GUIDE.md](SETUP_GUIDE.md)

## 💡 Key Concepts

### Money Never Disappears

```
User withdraws KSh 5,000 from M-Pesa to Cash:

❌ Old Apps:  M-Pesa -5k → 🛒 Expense Category
✅ BudgetMind: M-Pesa -5k → Cash +5k (Transfer, no budget impact)
               Later when cash is spent → Deduct from budget
```

### Account-Centric Model

Instead of one "wallet" category, BudgetMind models **real account types**:

- **M-Pesa** - Mobile money (primary for Kenya)
- **Bank** - Salaried deposits
- **Cash** - Physical money
- **Savings** - Intentional savings accounts
- **Investment** - Stocks, bonds, mobile-based investment apps
- **Business** - Business or side-hustle income

Money moved between these is a **Transfer**, not an expense.

### Transactions, Not Magic

Every transaction has a **status**:
- **Confirmed** - Definitely happened (manual entry, API confirmation)
- **Pending** - Waiting for reconciliation (deep-link payment initiated, detection needs confirmation)

Only confirmed transactions affect your budget.

### Money Math is Real

```
Budget Remaining = Budget Amount - Confirmed Expense Transactions
Daily Target = Remaining / Days Left
Account Balance = Starting Balance + Confirmed Income - Confirmed Expenses ± Transfers
```

All calculations are derived from the transaction ledger, not read from external APIs (which could drift).

## 🛠️ Tech Stack

| Layer | Technology | Why |
|-------|-----------|-----|
| **Mobile** | Flutter 3.0+ | Cross-platform, great performance, native feel |
| **Backend** | Node.js/Express | Fast, handles concurrent requests, JavaScript ecosystem |
| **Database** | MongoDB | Document database fits JSON-like financial data, fast aggregation pipelines |
| **Auth** | Firebase Auth | Handles phone verification, biometric re-auth, OAuth |
| **Payments** | M-Pesa Daraja | Official Safaricom API, server-side callbacks |
| **Hosting** | TBD | AWS, DigitalOcean, or self-hosted |

## 📊 Data Model

### Core Entities

| Entity | Purpose | Key Fields |
|--------|---------|-----------|
| **User** | Identity | email, phone, full_name, preferred_currency |
| **Account** | Where money sits | name, type, starting_balance, current_balance |
| **Transaction** | Money movement | type, amount, from/to_account, category, status |
| **Category** | Expense buckets | name, custom (bool) |
| **BudgetCycle** | Monthly budgets | start_date, end_date, budget_amount, payday_rule |
| **FinancialIntention** | Goals | name, cycle_id, progress |
| **RecurringTemplate** | Bill reminders | merchant, category, amount_range, cadence |

See [PRD](budgetmind-prd-v2.md) for complete schema.

## 🎨 Design System

**Principle:** Dark mode for ease-of-use, premium feel. Glassmorphism with depth layers.

### Color Palette
- **Primary**: `#1F7A5C` (Emerald - deliberately different from M-Pesa's green)
- **Accent**: `#E3B341` (Gold - savings milestones)
- **Danger**: `#C2483B` (Brick red - warnings, not alarm-red)
- **Background**: `#0F1410` (Near-black with forest whisper)

### Typography
- **Display**: Space Grotesk (hero numbers, screen titles)
- **Body**: Inter (labels, main content)
- **Data**: JetBrains Mono (transaction amounts, tables)

**Signature interaction**: Animated glowing trace when money transfers between accounts (respects `prefers-reduced-motion`).

See [Design System](budgetmind-design-system.md) for full details.

## 📋 Phase 1 (MVP) Completion

**Target:** End-to-end budgeting without automation.

- [x] User registration & authentication
- [x] Account creation with starting balances
- [x] Transaction recording (all types)
- [x] Budget cycle setup
- [x] Dashboard with summary
- [x] Backend API fully functional
- [x] Frontend UI functional
- [ ] Advanced analytics screens
- [ ] Offline sync

**Status:** ✅ **MVP COMPLETE** - Fully functional for manual budgeting.

## 🗓️ Future Phases

### Phase 2: Payment Automation
- M-Pesa STK Push (in-app payment with server confirmation)
- Airtel Money OAuth integration
- Pending/confirmed transaction reconciliation
- Card processor integration (TBD)

### Phase 3: Passive Detection (Android)
- `NotificationListenerService` for transaction detection
- On-device parsing (no raw SMS text transmitted)
- Learning-based merchant → category mapping
- Reconciliation against pending transactions

### Phase 4: Intelligence
- Mindset analysis ("65% of spending is Needs")
- Financial intention tracking
- Predictive insights ("Spending is 20% higher this month")
- AI coaching ("You're on track for savings goal")
- Savings challenges (round-up, no-spend streaks, goal sprints)

## 📖 Documentation

- **[SETUP_GUIDE.md](SETUP_GUIDE.md)** - Step-by-step setup for entire stack
- **[budgetmind-backend/README.md](budgetmind-backend/README.md)** - Backend API & architecture
- **[budgetmind-frontend/README.md](budgetmind-frontend/README.md)** - Frontend setup & components
- **[budgetmind-prd-v2.md](budgetmind-prd-v2.md)** - Complete product specification
- **[budgetmind-design-system.md](budgetmind-design-system.md)** - Visual design language
- **[budgetmind-build-prompt.md](budgetmind-build-prompt.md)** - Development guidelines

## 🔐 Security & Compliance

- ✅ All credentials via environment variables (never committed)
- ✅ Firebase ID token → backend JWT (two-factor auth)
- ✅ On-device parsing only (no raw financial data transmitted)
- ✅ ODPC registration required before public launch (Kenya DPA)
- ✅ Data Protection Impact Assessment required
- ⚠️ TODO: Rate limiting, database backups, biometric unlock

## 🧪 Testing Checklist

### User Journey
- [ ] Sign up with email/password
- [ ] Create 3 accounts (M-Pesa, Bank, Cash) with starting balances
- [ ] Set up monthly budget (KSh 50,000) with payday
- [ ] Record expense (Food, KSh 200)
- [ ] Record transfer (M-Pesa → Cash, KSh 5,000)
- [ ] Verify balances updated correctly (budget unaffected by transfer)
- [ ] View dashboard with summary
- [ ] Logout and re-login

### API Testing
```bash
# Health check
curl http://localhost:3000/api/health

# Register (need Firebase ID token)
curl -X POST http://localhost:3000/api/auth/register \
  -H "Authorization: Bearer <firebase-token>" \
  -H "Content-Type: application/json" \
  -d '{"firebaseUid":"123","email":"test@ex.com","phoneNumber":"+254...","fullName":"Test"}'

# Create account
curl -X POST http://localhost:3000/api/accounts \
  -H "Authorization: Bearer <jwt-token>" \
  -d '{"name":"M-Pesa","type":"mpesa","startingBalance":10000}'
```

## 🤝 Contributing

This is a production codebase. When adding features:

1. Follow existing folder structure
2. Implement comprehensive error handling
3. Use TypeScript/Dart types for safety
4. Add tests for money math (balance calculations, transfers)
5. Update documentation
6. Log changes in git commits

## 📞 Support

- **Issues?** Check [SETUP_GUIDE.md](SETUP_GUIDE.md) troubleshooting section
- **Database questions?** See [budgetmind-backend/README.md](budgetmind-backend/README.md#money-math)
- **Design questions?** See [budgetmind-design-system.md](budgetmind-design-system.md)
- **Product questions?** See [budgetmind-prd-v2.md](budgetmind-prd-v2.md)

## 📈 Roadmap

| Phase | Timeline | Focus |
|-------|----------|-------|
| **1 - MVP** | ✅ Complete | Manual entry, budgeting, accounts |
| **2 - Automation** | Q3 2026 | M-Pesa STK Push, Airtel Money |
| **3 - Detection** | Q4 2026 | Android notifications, parsing |
| **4 - Intelligence** | Q1 2027 | Insights, coaching, challenges |

## 📄 License

Proprietary - BudgetMind Inc.

Built with ❤️ for personal financial wellbeing in Kenya.

---

**Ready to get started?** → [SETUP_GUIDE.md](SETUP_GUIDE.md)
=======
# budgetmind
world class budget setter and funds audit
>>>>>>> 9330bb29f65a0e6037d3abb5cbdbaaff45b06bba
