# BudgetMind — Frontend Design Direction

*Paste this alongside `budgetmind-prd-v2.md` and `budgetmind-build-prompt.md`. This is the visual language for every screen you build across all four phases.*

---

## Design Thesis

BudgetMind's entire product insight is that money doesn't disappear when it changes pockets — a cash withdrawal is a transfer, not an expense. The UI should make that felt, not just correct in the database. The interface is built from **accounts as tangible surfaces** that money visibly moves between, on a dark, premium, almost tactile backdrop that treats checking your finances as a calm ritual instead of a chore or an anxiety trigger.

## Deliberately Excluded — And Why

Don't add these back in, even if they seem "trendy":

- **Neumorphism** — soft-UI shadows collapse contrast between interactive and static elements. That's a real accessibility failure, not a style preference, and unacceptable in an app people trust with money.
- **Neo-Brutalism, Cyberpunk, Y2K, Memphis, Terminal/Gaming UI** — all read as loud, niche, or dev-tool-coded. Wrong register for salaried employees, students, and families managing real budgets.
- **Maximalism, dense editorial/magazine layouts** — fight the core job of a dashboard, which is "tell me my number in under a second."
- **Skeuomorphism, isometric/3D illustration, holographic/spatial UI** — none of these serve a data-first mobile app; skip them.

## Color System

Dark mode is the primary experience — premium, easy on the eyes for an app people check daily, and it makes the glass/gradient layering actually work. Light mode uses the same tokens inverted.

| Token | Hex | Use |
|---|---|---|
| `bg-base` | `#0F1410` | Near-black with a whisper of forest green — the canvas |
| `surface` | `#1A211C` | Card/panel base, before glass blur is applied |
| `primary` (emerald) | `#1F7A5C` | Brand, primary actions, positive money movement |
| `accent` (gold) | `#E3B341` | Savings, milestones, progress fills — used sparingly |
| `danger` (brick) | `#C2483B` | Overspend, warnings — muted, not alarm-red; this is a companion, not a scold |
| `info` (dusty blue) | `#5B8AA6` | `pending` transaction status specifically |
| `text-primary` | `#ECEFEA` | Soft warm white, not pure white |
| `text-muted` | `#8B968E` | Secondary text, captions |
| `bg-light` (light mode) | `#F1F4F0` | Cool sage-white, not a generic cream |

**Do not use `#3aa335` or near-equivalents as the primary brand color.** That's Safaricom's own M-Pesa green — close enough to it and the app reads as riding their identity instead of building its own. The emerald above is deliberately a different, deeper hue family.

## Typography

Three roles, chosen for what the content actually needs, not for character alone:

- **Display — Space Grotesk.** Hero balance numbers, budget-remaining figures, screen titles. Distinctive, geometric, confident at large sizes.
- **Body — Inter.** Everything else: labels, descriptions, settings. Calm, extremely legible, handles English/Swahili mixed content well.
- **Data — JetBrains Mono (or IBM Plex Mono).** Transaction amounts and anywhere numbers appear in a list or table. Tabular figures so shillings align in a column — this is a functional choice, not decoration, in a ledger UI.

## Layout Language

- **Bento grid dashboard.** Budget remaining, daily target, days left, savings progress, and category breakdown as bento cells of varying size and weight — biggest number gets the biggest cell.
- **Glass cards over a mesh-gradient backdrop.** Frosted, translucent surfaces (`surface` token + blur) floating over a soft, low-saturation aurora gradient built from `primary` and `accent` — subtle enough to feel atmospheric, never a rainbow wash.
- **Depth through layering, not skeuomorphic shadow tricks.** Two or three z-levels max: backdrop → glass surface → floating action elements.

## Signature Interaction

Spend the one bold move here, and keep everything else disciplined: **when a transfer happens — a cash withdrawal, a move to savings — animate a small glowing trace that visibly travels from the source account's bento cell to the destination's, with the two balances ticking in sync.** This is the app's core thesis made visible: the money didn't vanish, it moved. Reserve motion like this for transfers specifically; don't scatter animation across every tap.

Respect `prefers-reduced-motion` — the trace becomes an instant, non-animated state change instead of being skipped silently.

## Component Patterns

- **Quick-add:** a bottom-sheet flow triggered by a floating action button, fast enough to feel like a command palette even though it's touch-first — category, amount, source, optional mindset tag, in one continuous sheet, not four separate screens.
- **Transaction rows:** merchant + category on the left, amount in `Data` mono on the right, a small status dot (`info` blue for pending, `primary` green for confirmed) — this should visibly reflect the pending/confirmed field in the data model, not just look nice.
- **Empty and error states:** written in the interface's own voice, plain and specific about what happened and what to do next — never vague, never apologetic filler.

## Accessibility & Quality Floor

Non-negotiable regardless of how the visual direction evolves: WCAG AA contrast minimums on every text/background pairing (glass surfaces make this easy to violate by accident — check it), visible keyboard/focus states, full functionality with reduced motion on, and no information conveyed by color alone (the pending/confirmed dot also needs a label or icon, not just a color difference).

## Flutter Implementation Notes

- Define the token table above as a `ThemeExtension` so light/dark and any future theme work pulls from one source, not scattered hex literals.
- Load the three typefaces via the `google_fonts` package.
- Build the glass-card effect with `BackdropFilter` + a semi-transparent `surface` fill; keep blur radius modest on lower-end Android devices for performance.
