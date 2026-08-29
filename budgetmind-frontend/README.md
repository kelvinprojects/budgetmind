# BudgetMind — Frontend (Flutter)

Personal finance mobile app for the Kenyan market built with Flutter.

## Project Structure

```
budgetmind-frontend/
├── lib/
│   ├── main.dart                 # App entry point
│   ├── firebase_options.dart     # Firebase configuration
│   ├── config/
│   │   └── constants.dart        # API config, app constants
│   ├── theme/
│   │   └── theme.dart            # Design system, theme config
│   ├── models/
│   │   └── models.dart           # Data models (User, Account, Transaction, etc.)
│   ├── services/
│   │   ├── api_service.dart      # HTTP client, API endpoints
│   │   └── auth_service.dart     # Firebase auth wrapper
│   ├── providers/
│   │   ├── account_provider.dart # Account state management
│   │   ├── transaction_provider  # Transaction state management
│   │   ├── budget_provider.dart  # Budget state management
│   │   └── category_provider.dart# Category state management
│   ├── screens/
│   │   ├── splash_screen.dart
│   │   ├── auth/
│   │   │   ├── login_screen.dart
│   │   │   └── register_screen.dart
│   │   ├── onboarding/
│   │   │   └── onboarding_screen.dart
│   │   └── home/
│   │       └── dashboard_screen.dart
│   └── widgets/                  # Reusable UI components
├── pubspec.yaml                  # Dependencies
├── android/                      # Android native config
├── ios/                          # iOS native config
└── README.md                     # This file
```

## Design System

### Color Palette

Built on a **dark-first** philosophy with emerald brand color:

- **bg-base**: `#0F1410` - Near-black with forest green whisper
- **surface**: `#1A211C` - Card/panel backgrounds
- **primary (emerald)**: `#1F7A5C` - Brand & positive actions
- **accent (gold)**: `#E3B341` - Savings & milestones
- **danger (brick)**: `#C2483B` - Warnings & errors
- **info (dusty blue)**: `#5B8AA6` - Pending status
- **text-primary**: `#ECEFEA` - Main text
- **text-muted**: `#8B968E` - Secondary text

### Typography

- **Display**: Space Grotesk (bold, hero numbers)
- **Body**: Inter (labels, descriptions, main content)
- **Data**: JetBrains Mono (transaction amounts, tables)

### Layout

- **Bento grids** for dashboards
- **Glass cards** (frosted surfaces with backdrop blur)
- **Two-level depth** (backdrop → surface → floating)
- **Animated transfer traces** for money movements (respects `prefers-reduced-motion`)

## Setup

### Prerequisites

- Flutter 3.0+
- Dart 3.0+
- Firebase project
- Backend API running (see [backend README](../budgetmind-backend/README.md))

### Installation

1. **Install packages**
   ```bash
   flutter pub get
   ```

2. **Configure Firebase**
   ```bash
   # Install FlutterFire CLI
   dart pub global activate flutterfire_cli
   
   # Configure for your Firebase project
   flutterfire configure
   ```

3. **Update API Base URL**
   Edit `lib/config/constants.dart` and set `ApiConfig.baseUrl` to your backend:
   ```dart
   static const String baseUrl = 'http://your-backend:3000/api';
   ```

4. **Run the app**
   ```bash
   # Debug
   flutter run
   
   # Release
   flutter run --release
   ```

## Features (Phase 1 MVP)

### Authentication
- Email/password registration and sign-in
- Firebase ID token verification
- JWT session tokens

### Onboarding
- Multi-step account setup
- Starting balance entry for each account
- Budget cycle and payday configuration

### Dashboard
- Real-time account balances
- Budget progress visualization
- Recent transaction list
- Total spending summary

### Account Management
- Create accounts (M-Pesa, Bank, Cash, Savings, Investment, Business)
- View account details and balance
- Manual balance reconciliation

### Transactions
- Record income, expense, and transfer transactions
- Category and mindset tag selection
- View transaction history with filters
- Pending/confirmed status tracking

### Budget
- Monthly budget setup with payday schedules
- Budget remaining calculation
- Daily spending target
- Spending by category breakdown

## State Management

Uses **Provider** for state management:

- **AccountProvider** - Account CRUD and balance operations
- **TransactionProvider** - Transaction creation and history
- **BudgetProvider** - Budget cycles and analytics
- **CategoryProvider** - Category management
- **AuthService** - Firebase authentication

## API Integration

### Authentication Flow

1. User signs up with email/password via Firebase
2. Firebase returns ID token
3. App exchanges ID token for backend JWT via `/auth/register`
4. JWT stored in SharedPreferences
5. Subsequent requests include Authorization header

### Request/Response Pattern

All API calls use `ApiService`:

```dart
final apiService = ApiService();

// Get bearer token automatically added to requests
final accounts = await apiService.getAccounts();

// Save/retrieve tokens
await apiService.saveToken(token);
final token = await apiService.getToken();
```

## Key Data Models

### User
```dart
User(
  id: String,
  email: String,
  fullName: String,
  phoneNumber: String,
  preferredCurrency: String,
)
```

### Account
```dart
Account(
  id: String,
  name: String,
  type: String, // 'mpesa', 'bank', 'cash', 'savings', etc.
  currentBalance: double,
  startingBalance: double,
)
```

### Transaction
```dart
Transaction(
  id: String,
  type: String, // 'income', 'expense', 'transfer'
  amount: double,
  fromAccountId: String?, // for transfers/expenses
  toAccountId: String?, // for transfers/income
  categoryId: String?,
  status: String, // 'pending' or 'confirmed'
  transactionDate: DateTime,
)
```

### BudgetCycle
```dart
BudgetCycle(
  id: String,
  startDate: DateTime,
  endDate: DateTime,
  budgetAmount: double,
  paydayRule: String,
)
```

## Money Math

### Budget Remaining
```
Remaining = Budget Amount - Total Confirmed Expenses
Daily Target = Remaining / Days Left
```

### Account Balance
- Derived from starting balance + all confirmed transactions
- Transfers do NOT affect budget (only move between accounts)
- Only expenses count against budget

## Testing

### Manual Testing Checklist

- [ ] Registration and login flow
- [ ] Account creation with starting balances
- [ ] Budget cycle setup
- [ ] Add expense transaction
- [ ] Add transfer transaction (account to account)
- [ ] View dashboard with updated balances
- [ ] Monthly budget calculation
- [ ] Category filtering
- [ ] Logout and re-login

## Error Handling

API errors from Dio interceptor:

- **401 Unauthorized** - Token expired, user redirected to login
- **4xx Client Errors** - Validation or client-side issues
- **5xx Server Errors** - Backend failures

All errors shown via `SnackBar` notifications.

## Performance Optimizations

- **Lazy loading** for transaction lists (pagination)
- **Image caching** and SVG optimization
- **Provider rebuilds** only affected widgets
- **Glassmorphism** with optimized blur radius on lower-end devices

## Phase 1 Completion Checklist

- [x] Theme and design system implemented
- [x] Authentication screens (login, register)
- [x] Firebase auth integration
- [x] API service with interceptors
- [x] Account management (create, list, balance)
- [x] Transaction recording (all types)
- [x] Budget cycle setup
- [x] Dashboard with summary
- [x] Provider-based state management
- [ ] Transaction filtering and search
- [ ] Budget analytics screens
- [ ] Savings goals tracking
- [ ] Push notifications
- [ ] Offline mode (local SQLite storage)

## Phase 2 & Beyond

- **Payment Automation**: In-app M-Pesa STK Push, Airtel Money OAuth
- **Passive Detection** (Android): NotificationListenerService integration
- **Intelligence**: Mindset insights, financial coaching, recommendations
- **Advanced Features**: Savings challenges, investment tracking, shared budgets

## Contributing

When adding features:

1. Follow existing folder structure
2. Use Provider for state management
3. Follow design system colors and typography
4. Add error handling with user feedback
5. Test integration with backend

## Debugging

Enable logging:
```dart
// In main.dart
if (kDebugMode) {
  ApiService().enableLogging();
}
```

View Firebase console:
```bash
firebase emulators:start
```

## Support

- Issue with Firebase? Check `firebase_options.dart` configuration
- Backend not responding? Verify `ApiConfig.baseUrl` and that backend is running
- Build errors? Run `flutter clean && flutter pub get`
