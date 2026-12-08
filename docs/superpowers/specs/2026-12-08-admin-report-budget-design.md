# Admin: monthly report PDF + AI budget cap

Date: 2026-12-08 · Branch: `admin-report-budget` · One PR

## Why

For the PSM demo and report. The PDF gives a ready, printable one-page summary for the report's appendix. The budget cap shows cost control: AI spending can't run past a limit the admin sets.

## Goals

1. **Monthly report.** On the Overview page, an admin picks a month and downloads a one-page A4 PDF (mockup **B · Formal**, https://claude.ai/artifact/VFWUeEtA35mtEPATSWAVm3, the "Formal" artboard).
2. **AI budget.** In Settings, an admin sets a monthly AI budget in USD. When this month's estimated cost reaches it, no new design can start until the next KL month or until the budget is raised. The Overview and the alert emails warn at 80% and 100%.

## Non-goals

- No CSV version of the report, and no server-made PDF.
- No real provider bill: the cost stays the flat estimate from `COST` in `backend/utils/admin.js`.
- No per-user budget, and no budget on IKEA (it has its own quota).
- No change to the AI pause switch.

## Anti-goals

- A budget that blocks designs when no budget is set. Empty or 0 means off.
- A budget block that has to be undone by hand each month.
- Numbers in the PDF that disagree with the console pages for the same month.

## Approaches

**Report**
- **Picked:** the numbers come from a new endpoint, `GET /api/admin/report?month=YYYY-MM`, and the admin console builds the PDF with the `pdf` package the app already uses. The download reuses `download_web.dart`. This means the numbers can be tested in the backend, and no new dependency is needed.
- Rejected: building the PDF on the server (pdfkit/puppeteer). That is a new, heavy dependency that doesn't match the existing design PDF.
- Rejected: printing an HTML page. Flutter web can't control the print layout.

**Budget**
- **Picked:** a check worked out on each request in `POST /api/ai/generations`, next to the `aiPaused` check. The block lifts by itself in a new month, or when the budget is raised.
- Rejected: turning `aiPaused` on automatically. It would need undoing by hand, and it blurs "paused by an admin" with "over budget".

## Design

### Shared: this month's cost

Move the cost part of `GET /admin/usage` into one helper, for example `monthCost(month)` in `backend/utils/admin.js`. It returns `{ okByKind, byKind, cost, okRate, avgMs }` and keeps today's rules: cached IKEA hits don't count, and the cost is worked out from successful calls only. `/usage`, `/report`, the budget check and the attention item all use it, so the numbers always match.

### Budget

- **`AppSettings.aiBudget`:** a number (USD), `null` by default, meaning off. `PATCH /admin/settings { aiBudget }` accepts `null`, or a number from 0.01 to 1000 with at most 2 decimals; anything else gets a 400. The audit log records "AI budget set to $10.00" or "AI budget off". `GET /settings` returns it.
- **Gate:** in `POST /generations`, after the `aiPaused` check, if `aiBudget` is set and `monthCost(klMonth()).cost >= aiBudget`, the request gets **503** `{ code: 'ai_budget', error: PAUSED_MESSAGE }`. The user sees the same friendly "paused" text as for a pause; the budget is never shown to users. Admin accounts are blocked too, as they are by the pause.
  - The app needs no change. `BillingService.startGeneration` (lib/services/billing_service.dart) shows the body's `error` for any status other than 201 or 402, as it does for `ai_paused` today.
- **Overshoot:** designs that are already running finish, so the cost can go a few cents past the budget. That is accepted. Add a `ponytail:` note that the check is not atomic.
- **Attention item:** `buildAttention` gains `aiCost` and `aiBudget`, with key `budget`, kind `system`.
  - At 80% or more it is a warning: "AI budget at 84%", with the body "$8.40 of $10.00 estimated this month."
  - At 100% or more it is critical: "AI budget reached", with the body "New designs are blocked until 1 Jan or until the budget is raised."
  - The action is "Open Settings".
  - `systemAlerts()` in `alerts.js` passes the same two values, so the hourly email picks it up. The existing new-or-worse rule handles repeats.
- **Settings page:** a "Monthly AI budget" card with a USD field, Save, a Clear (off) button, and the line "$5.29 of $10.00 used this month (53%)" with a thin progress bar. When the budget is off, it says "No budget set: designs are never blocked for cost."

### Report

**`GET /admin/report?month=YYYY-MM`.** The month defaults to the current KL month; a bad month gets a 400. The response has `{ month, generatedAt, current, previous, daily, ai, ratings, budget }`, where `current` and `previous` (the month before) each hold:

- `newUsers`: users who are not admins with `createdAt` in the month.
- `activeUsers`: distinct non-admin `userId`s of `AppEvent` type `active` in the month. It is `null` when the month starts more than 90 days back, because of the `AppEvent` TTL.
- `avgDailyActive`: the mean of the per-day distinct counts, over the days of the month up to today. It is `null` in the same case, rounded to 1 decimal.
- `designs`: Generations with `kind: 'design'` and `status: 'counted'` in the month.
- `cost`: from `monthCost`.
- `likedPct`: `round(up / (up + down) * 100)` over Designs whose `rating.ratedAt` is in the month. It is `null` when nothing was rated.

The other fields:

- `daily`: one row per KL day of the month, `{ date, n }`, with 0 for missing days. It is `[]` when the month is too old.
- `ai`: `{ byKind: { vlm, llm, image, ikea }` (counts) plus the cost per kind, the `total`, `okRate` and `avgMs` }, for the current month.
- `ratings`: `{ rated, up, down, feedbackCount, feedbackAvg, support, supportResolved, topStyle: { name, n } | null }`. `topStyle` is the most common `Design.style` among designs created in the month.
- `budget`: `{ amount, pct } | null`, using today's `aiBudget` setting.

Admins are left out everywhere, as on App activity. The month bounds come from `monthRange` (KL time).

**PDF (lib/admin).** The layout follows mockup B:

- A title, "Monthly Report: November 2026", with the period and the time it was made.
- §1 Summary: a table with columns Measure, this month, last month and Change. Change is a %, or "pts" for liked%, or "—" when last month is 0 or null.
- §2 Daily active users: a bar chart drawn with `pdf` widgets and a "Figure 1" caption that names the peak day.
- §3 AI usage and cost: a table, plus a line on the budget, success rate and average time.
- §4 Ratings and feedback: a table.
- A footer with the note about the estimate, and "Page 1 of 1".

Use the fonts the existing design PDF already bundles. Where a value is `null`, show "—"; for an old month, the chart becomes the line "Daily activity is kept for 90 days only." The file is named `forgeroom-report-2026-11.pdf`.

**Overview button.** A "Monthly report" button opens a small dialog with a month dropdown (this month and the 11 before it, newest first) and Download. The button shows a spinner while it works, and a snackbar on error.

## Tests

- **Backend (`node --test`):**
  - `monthCost` matches what `/usage` gave before the move.
  - `/report` gets its numbers right on seeded data: admins are left out, previous month, a month older than 90 days gives `null`, and a bad month gives 400.
  - The budget: off, under, and at or over the budget give 503 `ai_budget`, and a new month lifts the block.
  - PATCH validation.
  - `buildAttention` gives a warning at 80% and critical at 100%.
- **Flutter:**
  - The Settings budget card: save, clear, and the used line.
  - The report dialog calls the API with the chosen month.
  - The PDF builder runs on fake data without throwing, including the `null` / old-month case.
- **Live check:** GET calls only, plus one PATCH that sets a budget below the current cost, then a `POST /generations` with a temp user to see the 503, then the budget is cleared. No AI tokens are used. A temp admin token is deleted afterwards. Download the PDF and look at it.

## Left to the builder

- The exact `pdf` widget code, bar sizes and table spacing, kept close to mockup B.
- Where the dialog's code lives: a small file under `lib/admin/`.
- Whether the report endpoint runs its queries in one `Promise.all`.
