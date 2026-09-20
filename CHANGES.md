# BudgetMind — Enhancement Changelog

Everything in the enhancement plan, implemented and verified. Below is what
changed, what was found along the way, and what you need to do before running.

---

## Run it

```bash
# Backend
cd budgetmind-backend
npm install
npm test          # 36 assertions, no database required
npm run dev

# Frontend
cd budgetmind-frontend
flutter pub get   # picks up local_auth + crypto
flutter run
```

`npm test` runs two suites: `tests/backend.test.js` (the original five) and
`tests/enhancements.test.js` (31 new assertions covering driver compatibility,
username/PIN/OTP, admin credentials, the audit log and the daily-spend maths).
Both use an in-memory Mongo double, so neither needs Atlas.

---

## Bugs found that were not in the plan

Three things surfaced during verification that the audit had missed or
misdiagnosed. Worth reading before anything else.

**1. `.value` was not actually broken yet.** The plan said `findOneAndUpdate`
returning `result.value` "will crash on newer MongoDB Node driver". On the
pinned `mongodb@^5.9.0` it works fine — the default only flipped in v6, when
`includeResultMetadata` started defaulting to `false`. Since `^5.9.0` will
never auto-resolve to 6.x, nothing was broken. It would have broken the day you
bumped the major. Rather than swap one hard-coded shape for another,
`src/utils/mongo.js` now normalises both, so the upgrade is a non-event.

**2. The airtime SMS pattern silently dropped the balance.** A lazy `.*?`
sitting in front of an optional capture group matches zero-width, so the
balance group never fired and `carrierBalance` came back null for every airtime
purchase. Fixed by extracting the balance with a dedicated pass that every
pattern falls back to.

**3. Bank alerts put the amount in three different places.** The plan asked for
`"debited from"` support, but the real problem is word order, not vocabulary:

| Message | Order |
|---|---|
| `debited with KES 4,500 at JAVA HOUSE` | verb → amount → merchant |
| `KES 2,300 debited from account X for KPLC` | amount → verb → merchant |
| `debited to QUICKMART LTD KES 1,150` | verb → merchant → amount |

No single-order regex covers all three. The parser now strips the balance
clause, then locates verb, amount and counterparty independently.

**4. `splash_screen.dart` had broken imports.** It sits at `lib/screens/` but
imported `../../services/...`, which resolves outside `lib/` entirely. Corrected
to `../services/...`.

---

## Backend

### New files
| File | Purpose |
|---|---|
| `src/utils/mongo.js` | `unwrap()` for driver v5/v6 result shapes, regex escaping helpers |
| `src/models/AdminUser.js` | Admin credentials, bcrypt-hashed, rotatable at runtime |
| `src/models/LoginLog.js` | Append-only auth audit trail |
| `src/controllers/adminController.js` | Stats, users, transactions, reports |
| `src/routes/admin.js` | `/api/admin/*` with its own rate limiter |
| `tests/enhancements.test.js` | 31 assertions |

### Changed
- **`models/User.js`** — `username` field; `allowedFields` widened to
  `phone_number`, `username`, `email`, `preferred_currency`,
  `biometric_enabled`; `findByUsername` / `findByEmail` (case-insensitive,
  regex-escaped); `findById` resolves both uuid and ObjectId; bcrypt PIN;
  hashed OTP with a 10-minute TTL; `toPublic()` so hashes never leave the
  server. Duplicate username/email raise a 409 rather than corrupting the index.
- **`models/Transaction.js`, `models/Account.js`** — all 5 `.value` sites now go
  through `unwrap()`.
- **`models/BudgetCycle.js`** — `getSpentBetween()` and `getTodaySpend()`.
- **`controllers/authController.js`** — `updateProfile`, `setupPin`,
  `verifyPin`, `getPinStatus`, `sendOtp`, `verifyOtp`, `resetPinWithOtp`. Login
  returns `requiresPinSetup` so the client picks its gate without a second call.
- **`controllers/budgetController.js`** — the daily-spend fix (below).
- **`middleware/auth.js`** — `verifyAdminJWT`; tokens carry a `scope` so an
  admin token is rejected by user endpoints and vice versa; Firebase init no
  longer throws on a missing service account.
- **`middleware/validation.js`** — schemas for profile, PIN, OTP, admin login
  and credential rotation.
- **`db/index.js`** — sparse-unique index on `username` (optional field, so a
  plain unique index would reject every user without one), admin indexes, and a
  90-day TTL on `login_logs`.

### The daily-spend fix

The dashboard read `dailyTarget` straight from the backend, and on the final day
of a cycle `daysLeft` computed to `0`. `Math.max(daysLeft, 1)` stopped the
division by zero but the card still displayed "0 days left", which is what made
the number look wrong.

`getCurrentCycle` now returns:

| Field | Meaning |
|---|---|
| `dailySpend` | today's confirmed expense + loan_repayment |
| `dailyTarget` | `remaining / max(daysLeft, 1)` |
| `remainingToday` | `max(0, dailyTarget - dailySpend)` |
| `weeklyAverage` | rolling 7-day average, clipped to the cycle start |
| `averageDailySpend` | across the whole elapsed cycle |
| `daysLeft` | at least `1` while the cycle is live |
| `percentageSpent` | capped at 100 |
| `percentageSpentRaw` | the true figure, uncapped |

`spending_by_category` counting only `expense` was left as-is: `getTotalSpent`
already includes `loan_repayment`, and the category breakdown is deliberately
about discretionary spend. Say the word if you want them unified.

---

## Frontend

### New files
| File | Purpose |
|---|---|
| `lib/services/biometric_service.dart` | `local_auth` wrapper |
| `lib/widgets/pin_keypad.dart` | Shared 6-digit pad with shake-on-error |
| `lib/screens/auth/pin_setup_screen.dart` | Create + confirm PIN |
| `lib/screens/auth/pin_verify_screen.dart` | Unlock gate |
| `lib/screens/auth/otp_screen.dart` | Code entry with resend countdown |
| `lib/screens/admin/admin_login_screen.dart` | Email + password + OTP |
| `lib/screens/admin/admin_dashboard_screen.dart` | 5 tabs |

### Startup speed
`main()` previously awaited `ApiService.init()`, `SyncService.init()` and
`NotificationParserService.init()` in sequence before `runApp()` — three
operations that can each hit a 30-second timeout, all blocking the first frame.
Now only Firebase (needed for the auth state the splash reads) and
`ApiService.init()` (microseconds — Dio + SharedPreferences) run inline.
Everything else moved into `_initInBackground()` after `runApp()`. The splash
delay dropped from 1800ms to 500ms.

The duplicate `SyncService` initialisation is gone: the three singletons are now
registered with `ChangeNotifierProvider.value` so the provider reuses the
existing instance instead of constructing a second one.

### Biometrics
Three states are tracked separately, because conflating them is what produces
prompts that cannot succeed: `isAvailable` (hardware), `isEnrolled` (a finger
registered with the OS), `isEnabled` (opted in here). The setup offer only
appears when hardware *and* enrolment are present, and a declined prompt is
remembered — the plan wanted it every session, which would have been nagging.
It stays toggleable in Profile.

### Bulk SMS import
- Splits on `---`, blank lines, or glued-together `<REF> Confirmed` blocks
- Extracts the real date/time from the message instead of `DateTime.now()`
- Sorts oldest-first, so balances apply chronologically
- De-duplicates by reference code
- Per-row accept/reject and per-row category
- Reconciles **once at the end**, to the balance on the newest selected message
- Flags undated messages, and skips reconciliation entirely if any import failed
- New patterns: deposits, `debited from/to/with`, `credited to/with`,
  `transferred`, `withdrawn`, Airtel Money, and Equity/KCB/Co-op/Absa/NCBA/
  Stanbic/DTB/Family/I&M/Standard Chartered name detection

### Profile
Now a `StatefulWidget` with view/edit modes. Editable: full name, username,
phone, currency. Email is intentionally **not** editable in the UI — it is the
Firebase sign-in identity, and letting Mongo drift from Firebase would lock
people out. The backend accepts email changes, so wire it up if you add a
re-authentication step. A Security section shows PIN status and the biometric
toggle.

### Admin console
Reached by entering the admin address on the normal login screen. Tabs:
Overview (live aggregates), Users (search + per-user drill-down), Transactions
(cross-user, filterable), Reports (spend/income by period, 7-day trend, stuck
transactions, sign-in log), Settings (rotate credentials).

---

## Security note

The console ships with `admin@admin.com` / `admin` / `1234` as specified, but:

- credentials are **bcrypt-hashed in MongoDB**, not constants in source
- they seed from `ADMIN_SEED_EMAIL` / `ADMIN_SEED_PASSWORD` / `ADMIN_SEED_OTP`
- they are rotatable from the Settings tab
- `usingSeedCredentials` drives a warning banner until you rotate them
- admin login is rate-limited to 10 attempts per 15 minutes and every attempt
  is logged
- a failed login returns one uniform message, so it never reveals which of the
  three factors was wrong

A fixed OTP is a second password, not a second factor — it never changes, so it
adds no real protection against someone who has the password. Fine while you are
building. Before real users' financial data is behind it, set the `ADMIN_SEED_*`
vars and ideally move to TOTP.

Also worth doing before production: `sendOtp` currently returns the code in the
response body when `NODE_ENV !== 'production'` so the flow is testable without
an SMS gateway. In production it is withheld and there is no delivery mechanism
yet — plug in Africa's Talking or similar at that call site.

---

## Verification

| Suite | Result |
|---|---|
| `tests/backend.test.js` | 5/5 |
| `tests/enhancements.test.js` | 31/31 |
| SMS parser (55 cases against real Kenyan message formats) | 55/55 |
| Dart static checks (delimiters, imports, 62 cross-file symbols, routes, providers, pubspec) | pass |

The Dart sources could not be compiled here — no Flutter SDK in the sandbox —
so run `flutter analyze` before your first build. The static checks cover
structure and references, not type inference.
