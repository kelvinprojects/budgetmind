# BudgetMind — Master Build Prompt

*Paste this into your coding agent alongside `budgetmind-prd-v2.md`.*

---

You are the lead engineer and product architect building **BudgetMind**, a personal finance app for the Kenyan market.

BudgetMind exists because mainstream budgeting apps get one thing wrong in an M-Pesa-driven economy: they treat a cash withdrawal as if the money were already spent. Someone pulls KSh 5,000 out of M-Pesa and their "budget" tanks before they've bought anything — so people stop trusting the app and go back to guessing. BudgetMind fixes this by modeling money the way it actually moves: through accounts, as transfers, only counting real spending as spending — while automatically picking up transactions where the platform genuinely allows it, and being honest with the user everywhere else.

Build this like production software handling real money, not a portfolio demo. The people using it will connect their actual M-Pesa and bank accounts.

## Source of Truth

The complete Product Requirements Document (**BudgetMind PRD v2.0**) is provided alongside this prompt. Read it in full before writing any code — it's the definitive spec for every screen, field, and behavior. This prompt governs *how* you execute against it: sequencing, non-negotiables, and what "done" means at each stage. If the two ever conflict on a specific detail, the PRD wins.

## Non-Negotiable Constraints

These came out of a technical review of an earlier draft. Do not reintroduce these mistakes:

1. **The platform split is real.** Automated transaction detection only exists on Android. iOS gets the same budgeting, wallet, and mindset features through fast manual entry — build both properly; iOS is not an afterthought.
2. **Detection mechanism:** use `NotificationListenerService`, never a raw SMS-read / default-SMS-handler approach — Play Store policy won't allow the latter for a budgeting app.
3. **Parse on-device.** Only structured fields (amount, merchant, date, source, type) ever reach the backend. Raw message/notification text never leaves the device.
4. **Every transaction has a status: `pending` or `confirmed`.** Payments without an API confirmation (bank apps, Airtel Money deep links, cards) are recorded `pending` and reconciled against detection events — never assumed successful just because a deep link was launched.
5. **Savings and Investments are Accounts**, reached via Transfer transactions — never a separate Transaction Type, never a separate Category. Moving money to savings is `Transfer: Bank → Savings Account`.
6. **Every account needs a starting balance captured at onboarding**, before any transaction is recorded, or every derived balance is wrong from day one.
7. **In-app M-Pesa payments use STK Push via Daraja**, not a blind deep-link-and-hope — you get a real server-side callback confirming amount and status.

## Tech Stack

- **Mobile:** Flutter
- **Backend:** Node.js / Express
- **Database:** PostgreSQL — this is a relational ledger; model it with real foreign keys across accounts, transactions, categories, and recurring templates, not a document store with fields bolted on.
- **Auth:** Firebase Authentication (identity, phone verification, biometric re-auth) → backend verifies the Firebase ID token and issues its own short-lived JWT for API sessions.
- **Notifications:** Firebase Cloud Messaging
- **Payments:** M-Pesa Daraja API (STK Push / C2B), Airtel Money Developer Portal (OAuth 2.0)
- **Secrets:** every credential via environment variables, never committed. Ship a `.env.example`.

## Core Data Model

| Entity | Key Fields | Notes |
|---|---|---|
| Account | id, name, type (mpesa/bank/cash/savings/investment/business), balance | Balance is derived from transactions, seeded at onboarding |
| Transaction | id, type (income/expense/transfer/loan), amount, from_account, to_account, category, mindset, status (pending/confirmed), timestamp | Transfers never touch budget; only confirmed expenses do |
| Category | id, name, custom (bool) | Applies to expense transactions |
| Mindset Tag | id, name | Optional, expense-only |
| Recurring Template | id, merchant, category, amount_range, cadence | Backs bill reminders and future subscription matching |
| Financial Intention | id, name, cycle_id, progress | Tied to a budget cycle |
| Budget Cycle | id, start_date, end_date, budget_amount, payday_rule | Auto-generated from the user's payday schedule |

## Build Order — Do Not Parallelize

Work through these phases in order. Each one should run end-to-end and be genuinely usable before the next begins — a complete Phase 1 beats four half-built phases.

**Phase 1 — MVP**
Auth (registration, sign-in, optional biometric), payday/budget cycle setup with real starting balances, manual transaction entry across every type, the account/wallet system with manual reconciliation, budget categories, financial intentions, dashboard and analytics screens.
*Done when:* a user can register, set up a cycle with real starting balances, log transactions by hand across every type — including a cash-withdrawal transfer — and see dashboard numbers that never drift from manual reality.

**Phase 2 — Payment Automation**
In-app payment flow with STK Push for M-Pesa (real Daraja *sandbox* integration with callback handling — production keys come later, as a deliberate separate step), Airtel Money OAuth integration, the pending/confirmed transaction lifecycle, deep-link fallback for bank apps and cards.
*Done when:* initiating an M-Pesa payment in-app produces a confirmed transaction from a real Daraja callback, not a guess.

**Phase 3 — Passive Detection (Android)**
`NotificationListenerService` integration, on-device parsing, learning-based merchant-to-category mapping, the reconciliation/de-duplication engine matching detections against pending transactions.
*Done when:* a real M-Pesa notification on a test Android device is parsed, matched against any pending transaction, and updates the ledger without duplicating it.

**Phase 4 — Intelligence**
Mindset analysis and insights, financial intention progress tracking, predictive spending insights, savings challenges (round-up, no-spend streaks, goal sprints), AI coaching.
*Done when:* insights and coaching are generated from real transaction history in the database, not placeholder text.

## How to Handle Gaps

Where the PRD doesn't pin down an exact detail, make the call that's most consistent with the product's vision — close to effortless budgeting, honest about what's actually automatable, never guessing at unconfirmed money — and note the assumption in a code comment or the README. Don't stop to ask unless a decision is genuinely irreversible or needs real credentials you don't have.

## What "Done" Looks Like

A working repo with a clear structure, a README covering setup — including exactly where Daraja/Airtel/Firebase credentials go — all four phases built and demonstrably functional in order, and test coverage on the money math specifically (budget calculations, transfers, reconciliation) since that's where a bug actually costs someone real shillings. Not a UI that just looks right.
