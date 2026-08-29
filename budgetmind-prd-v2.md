# BudgetMind — Product Requirements Document

**Project Name:** BudgetMind (Working Name)
**Version:** 2.0 — supersedes v1.0
**Status:** Revised following technical & architecture review

---

## Revision Summary (v1.0 → v2.0)

- Added a **Platform & Regulatory Constraints** section (new §5) — automated detection is Android-only, and Kenya's Data Protection Act requires ODPC registration for financial-services data processing regardless of company size.
- Replaced "SMS or notifications" with a single, defensible mechanism: `NotificationListenerService`, on-device parsing, no raw message text transmitted off-device.
- Closed the payment-confirmation gap: STK Push for M-Pesa (server-side callback), an explicit `pending` transaction state, and reconciliation/de-duplication logic for every other payment method.
- Consolidated the data model (new §10): Savings and Investments are no longer competing as a Transaction Type, a Category, *and* a Wallet destination — they're Accounts, reached via Transfers.
- Added starting-balance capture to onboarding and a reconciliation/adjustment feature to the account system.
- Made payment-method integration reality explicit per method instead of treating M-Pesa, banks, Airtel Money, and cards as equally buildable.
- Resolved "Firebase Authentication or JWT" into one architecture.
- Split the old "Automation" milestone into **Payment Automation** and **Passive Detection**, since they have different platform ceilings and risk profiles.
- Defined a Recurring Transaction Template entity to back bill reminders and future subscription detection.
- Turned "Savings Challenges" from a stray line into three concrete features.

---

## 1. Vision

BudgetMind is an intelligent personal finance assistant that goes beyond expense tracking. It helps users understand where their money goes, why they spend it, and whether their spending aligns with their financial goals.

Unlike traditional budgeting apps that rely on manual expense entry, BudgetMind automatically detects transactions where the platform allows it, learns user behavior, categorizes spending, and delivers personalized financial insights — without pretending that automation works the same way everywhere.

## 2. Problem Statement

Most budgeting applications:

- Require manual entry of every expense.
- Show what was spent, not why.
- Treat cash withdrawals as expenses instead of transfers.
- Don't learn user spending habits.
- Miss transactions made outside the app.
- Don't guide users toward financial goals.

BudgetMind addresses these by combining automation (where the platform genuinely supports it), behavioral insight, and budgeting into one experience.

## 3. Target Users

Salaried employees, students, freelancers, business owners, families — anyone using M-Pesa and bank accounts regularly in Kenya.

## 4. Core Objectives

- Automatically build monthly budgets.
- Track spending automatically where the platform allows.
- Learn user spending patterns.
- Reduce manual data entry.
- Encourage intentional spending.
- Help users save more.
- Give meaningful financial insights.

## 5. Platform & Regulatory Constraints

This section governs every automated-detection and payment feature below — read it before implementing any of them.

- **Automated transaction detection is Android-only.** No iOS API grants third-party apps access to SMS or system-wide notification content the way Android does. iOS users get the full budgeting, wallet, and mindset feature set through fast manual entry — a different entry path, not a degraded product.
- **Detection uses notification access, not raw SMS reads.** Google Play restricts `READ_SMS` to apps registered as the user's default SMS handler, which isn't realistic for a budgeting app. `NotificationListenerService` is the narrower, defensible path — it still requires clear in-app disclosure and its own Play Console review, and Play's spyware policy specifically bars financial apps from exfiltrating SMS/notification history beyond core functionality.
- **Parsing happens on-device.** Only structured fields — amount, merchant, date, source account, transaction type — reach the backend. Raw message text never leaves the device.
- **ODPC registration is required from day one, not after traction.** Kenya's Data Protection Act mandates registration as a data controller/processor for financial-services entities regardless of company size or revenue. Budget for registration, a published privacy notice, and a Data Protection Impact Assessment before public launch.
- **Consent is explicit and separate from the OS permission dialog.** Before requesting notification access, the app states in plain language what's read, what's extracted, what's discarded, and how to revoke it.

## 6. User Registration

**First-Time Users** provide: Full Name, Email Address, Phone Number, Password, Preferred Currency, Preferred Payment Methods (M-Pesa, Bank Accounts, Airtel Money, Credit/Debit Cards).

**Returning Users:** Sign In, Forgot Password, Biometric Login (optional).

## 7. Initial Setup

- **Payday Schedule** — specific date, last Friday, first Monday, last working day (requires a Kenya public-holiday calendar to resolve correctly), weekly, biweekly, or custom recurring schedule (defined via an explicit rule builder, not left implicit).
- **Starting Balances (required):** the user enters the current balance of each account they intend to track. Without this, the ledger starts at zero and every derived balance is wrong until it happens to self-correct.

The app begins a new budgeting cycle based on the configured schedule.

## 8. Monthly Budget Cycle

When a cycle starts, the app surfaces: *"We detected your new budget period."* If income is detected from a supported source, it's suggested as the budget; otherwise the user is prompted to enter one. The user can edit or confirm either way.

## 9. Financial Intentions

At the start of each cycle, users select one or more intentions: save more money, reduce eating out, reduce impulse buying, build an emergency fund, pay school fees, prepare for travel, clear debt, invest more, buy a new phone, build business capital. Intentions drive reminders, insights, and progress tracking through the month.

## 10. Data Model

Four independent dimensions — not one list wearing three hats, which was v1.0's core structural problem.

| Dimension | Purpose | Examples |
|---|---|---|
| **Account (Wallet)** | Where value physically sits | M-Pesa, Bank Account, Cash Wallet, Home Cash, Business Cash, Savings Account, Investment Account |
| **Transaction Type** | The mechanical shape of the movement | Income, Expense, Transfer, Loan Received, Loan Repayment |
| **Category** | Semantic bucket — applies to Expenses only | Food, Transport, Rent, Shopping, etc. (§11) |
| **Mindset** | Optional behavioral tag — applies to Expenses only | Need, Impulse, Investment, Gift, Emergency (§14) |

**Savings and Investments are Accounts, not a Transaction Type or Category.** Moving KSh 5,000 into savings is a Transfer from Bank → Savings Account. It shows up in "Savings Progress" on the dashboard because the destination account is flagged as a savings account — not because "Savings" needs to exist anywhere else in the taxonomy.

**Recurring Transaction Template** — a separate entity (merchant, category, amount range, expected cadence) backing bill reminders now and subscription auto-detection later. Individual transactions can optionally link back to the template they matched.

**Transaction Status** — every transaction is `confirmed` or `pending`. This field is what makes §15's reconciliation possible, and it should exist in the schema from MVP even though most MVP transactions will be manually entered and immediately `confirmed`.

Loans are recorded as Income (received) or Expense (repayment) against a Loan account in MVP; ongoing liability tracking (principal, interest, repayment schedule) is explicitly deferred to the Future Enhancements debt-management item, not silently implied here.

## 11. Budget Categories

Default: Food, Transport, Shopping, Rent, Bills, Fuel, Entertainment, Healthcare, Education, Investments, Savings, Charity, Miscellaneous. Users can add custom categories. Categories apply to Expense transactions only (§10).

## 12. Wallet / Account System

Example: a user withdraws KSh 5,000. Instead of recording an expense, M-Pesa decreases and the Cash Wallet increases — a Transfer. The budget is only reduced when the cash is later spent.

- Starting balances are captured at onboarding (§7).
- **Reconciliation:** because balances are derived from the transaction ledger rather than read live from M-Pesa or bank APIs, drift is expected — a missed detection, an off-app transaction. Users can manually adjust any account balance at any time; the app records the adjustment as a labeled correcting transaction rather than silently overwriting history.

## 13. Smart Transaction Detection

Android only, via `NotificationListenerService`, with the explicit consent flow described in §5.

- Extracts amount, merchant, date, payment source, and transaction type on-device.
- New detections are created with `pending` status and matched against any existing pending in-app-initiated transaction (§15) before being surfaced to the user.
- Unmatched detections default to Uncategorized and prompt the user once; the mapping (e.g., Java House → Lunch, Shell → Fuel, Quickmart → Groceries) is saved for future automatic classification.
- iOS: no passive detection. Quick manual entry is the primary path (§15).

## 14. Mindset Classification (Behavioral Spending)

Every expense can optionally be tagged: Need, Planned, Investment, Gift, Helping Someone, Family, Celebration, Impulse, Emergency. This powers insights like "65% of spending was on Needs" or "4% was impulse spending" rather than a flat expense report.

## 15. Payment Flow & Transaction Confirmation

**In-app payment initiation:**

1. Select category → enter amount → select payment source → optional mindset tag → review.
2. **M-Pesa with a configured paybill/till:** initiate an STK Push via Daraja. The Daraja callback confirms success, amount, and timestamp server-side — the transaction is created `confirmed` directly.
3. **Any source without an API callback** (bank apps, Airtel Money via deep link, cards): launch the relevant app via deep link and create the transaction as `pending` immediately with the amount and category the user entered.

**Reconciling pending transactions:**

- A `pending` transaction is matched against incoming detection events (§13) by source account, amount, and a time window (e.g., ±30 minutes).
- Matched → status becomes `confirmed`; the detected amount is treated as source of truth if it differs from what was entered.
- No match within the window → the app asks the user to confirm or cancel; unconfirmed transactions don't count against the budget until resolved.

**Payments detected outside the app entirely** create the transaction directly from the detection event — only the category needs confirming, since the money has already moved and there's nothing to reconcile against.

**Integration reality per payment method:**

| Method | Integration Path | Status |
|---|---|---|
| M-Pesa | Safaricom Daraja API — STK Push / C2B | Production-track |
| Airtel Money | Airtel Africa Developer Portal, OAuth 2.0 | Separate integration effort — not a Daraja extension |
| Bank Accounts | No unified account-level API across Kenyan banks | Detection or manual entry only — not a payment-initiation channel |
| Credit/Debit Cards | Requires a payment processor (e.g., Pesapal, Flutterwave) — not yet selected | Stays out of MVP scope until a processor is chosen |

## 16. Dashboard

Current Budget, Remaining Budget, Total Spent, Savings Progress, Daily Spending Target, Days Remaining, Financial Intention Progress — plus breakdowns by Category, Transaction Type, Mindset, and Payment Source.

## 17. Analytics

Daily / Weekly / Monthly Spending, Category Breakdown, Income vs. Expenses, Savings Rate, Spending Trends, Mindset Distribution, Payment Source Usage.

## 18. Smart Insights

Examples: "Transport spending is 20% higher than last month." "Most impulse purchases happen on Friday evenings." "You're on track to hit your savings goal." "You've spent 80% of your dining budget."

## 19. Notifications & Engagement

New budget cycle reminder, budget nearing its limit, category overspending warning, recurring bill reminder, financial intention progress updates, savings milestone celebrations.

**Savings Challenges:**
- **Round-up:** round each expense up to the nearest KSh 50/100 and sweep the difference into a Savings Account.
- **No-spend streaks:** opt-in daily/weekly no-spend tracking with milestone notifications.
- **Goal sprints:** short, time-boxed savings pushes tied to a Financial Intention (e.g., "save KSh 5,000 in 10 days toward travel").

## 20. Security & Compliance

- Encrypted user data, secure authentication, biometric unlock (optional), PIN protection for sensitive financial information.
- No financial data shared without user consent.
- Explicit permission required before requesting notification access (§5), independent of the OS-level prompt.
- On-device parsing only — no raw SMS/notification text transmitted (§5).
- ODPC registration as Data Controller/Processor prior to public launch; Data Protection Impact Assessment completed before processing financial and behavioral data at scale.
- Published privacy notice covering exactly what's read, extracted, stored, and for how long.
- Purpose limitation: detection data is used only for transaction extraction — never for advertising or any secondary purpose.

## 21. Future Enhancements

AI-powered financial coaching, automatic subscription detection, shared family budgets, investment portfolio tracking, debt management (ongoing liability tracking per §10), goal-based budgeting, receipt scanning, voice expense recording, cross-device synchronization.

## 22. Technology Stack

- **Mobile:** Flutter
- **Backend:** Node.js / Express
- **Database:** PostgreSQL — a relational model fits the Account / Transaction / Category / Mindset structure in §10 well; expect real schema design (foreign keys across accounts, transactions, categories, templates), not a document store with fields bolted on.
- **Authentication:** Firebase Authentication for identity — it covers phone-number verification, which registration already requires, and biometric-backed re-auth. The backend verifies the Firebase ID token and issues its own short-lived JWT for API sessions. This resolves v1.0's "Firebase Authentication or JWT" into one architecture rather than an open choice.
- **Notifications:** Firebase Cloud Messaging
- **Analytics:** Flutter-native charting library (e.g., `fl_chart`) — finalize during MVP build
- **Payments:** M-Pesa Daraja API (STK Push / C2B), Airtel Money Developer Portal (OAuth 2.0), card processor TBD, deep links for bank apps and any method without a usable API

## 23. Milestones

1. **MVP** — Authentication, budgeting, manual transactions, wallet/account system with starting balances, dashboards.
2. **Payment Automation** — STK Push for in-app M-Pesa payments with a confirmed-transaction flow; Airtel Money integration; card processor decision.
3. **Passive Detection (Android)** — `NotificationListenerService`-based detection, on-device parsing, learning-based categorization, reconciliation/de-duplication engine.
4. **Intelligence** — Mindset analysis, financial intention tracking, predictive insights, AI coaching.

Splitting the old "Automation" milestone into 2 and 3 reflects that they have genuinely different platform ceilings (payment automation works on both platforms; passive detection is Android-only) and different risk profiles — they shouldn't be estimated as one uniform block of work.

## Final Product Vision

BudgetMind is a financial companion that combines budgeting, transaction tracking with an honest account of what's actually automatable, behavioral insight, cash management, and goal setting — built on a data model and payment architecture that hold up once real money and real edge cases hit them.
