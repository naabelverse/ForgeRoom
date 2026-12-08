# Admin monthly report PDF + AI budget cap: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** an admin can download a one-page A4 PDF report for any month, and can set a monthly AI budget that blocks new designs once this month's estimated cost reaches it.

**Architecture:** The backend does three things:
- It adds `ApiUsage.monthCalls(month)`, one source of this month's paid calls, used by the budget gate, the Overview, the alerts and the report.
- It adds `AppSettings.aiBudget`.
- It adds `GET /api/admin/report?month=`.

The Flutter admin console builds the PDF with the `pdf` package (already a dependency) and downloads it in the browser.

**Tech stack:** Node/Express + Mongoose (tests: `node --test`, models stubbed, no Mongo). Flutter web (tests: `flutter test`, `MockClient`).

**Spec:** docs/superpowers/specs/2026-12-08-admin-report-budget-design.md (approved 2026-12-08). The look is mockup B · Formal, https://claude.ai/artifact/VFWUeEtA35mtEPATSWAVm3

## Global Constraints

- One branch, `admin-report-budget`, and one PR. Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- No new dependencies, in npm or pub.
- The cost is the flat estimate `estimateCost()` / `COST` in backend/utils/admin.js, and is always labelled "estimated".
- **Budget values:**
  - `aiBudget` is `null` (off, the default) or a number from 0.01 to 1000 with at most 2 decimals.
  - Designs are blocked when `cost >= aiBudget`.
- **The block:**
  - Blocked requests get 503 `{ code: 'ai_budget', error: settings.pauseMessage || PAUSED_MESSAGE }`.
  - Users never see the budget amount.
  - Admin accounts are blocked too.
- **Attention item and alert:** key `budget`, kind `system`, action `Open Settings`. It is a warning at ≥80% and critical at ≥100%.
- **Report numbers:**
  - Admins are left out of every count.
  - Months are KL months (`monthRange`, `klMonth`, `lastMonths`).
  - Activity numbers (`activeUsers`, `avgDailyActive`, `daily`) are `null`/`[]` when the month starts more than 90 days before now.
- **PDF file and look:** the file name is `forgeroom-report-YYYY-MM.pdf`. It is one A4 page, black and white, with the bundled fonts (`DesignPdfFonts.load()`).
- **No AI tokens** in any test or live check (no `/api/ai/vlm|llm|image|ikea` calls).
- The mobile app is not changed. `BillingService.startGeneration` already shows `error` for any status other than 201/402.

## Review Focus

1. **The current month, part-way through:** `daily` stops at today, and `avgDailyActive` divides by the days so far, not by 30. The test goes in Task 2.
2. **January:** "previous" is December of the year before. The test goes in Task 2.
3. **The future or a malformed month** (`2027-05`, `2026-13`, `abc`) gives 400, not an empty report. The test goes in Task 2.
4. **Last month was 0 or null:** the Change column shows "—", never `Infinity`, `NaN` or `+100%`. The test goes in Task 4 (`changeLabel`).
5. **A month with no data at all:**
  - In the report, `likedPct`, `feedbackAvg`, `topStyle`, `okRate` and `avgMs` are `null`, not a crash or `NaN`. The test goes in Task 2.
  - The PDF still builds. The test goes in Task 4.
6. **The budget given as a string, 0, a negative, `10.005` or `1000.01`** gives 400, and `null` turns it off. The test goes in Task 1.

---

### Task 1: Backend: AI budget (setting, gate, attention item, alert)

**Files:**
- Modify: `backend/models/ApiUsage.js` (static `monthCalls`)
- Modify: `backend/models/AppSettings.js` (`aiBudget` + `DEFAULTS`)
- Modify: `backend/routes/admin.js`:
  - delete the local `monthCalls` (~line 468) and use `ApiUsage.monthCalls`;
  - in `/stats`, pass the budget to `buildAttention`;
  - in `settingsBody` / `PATCH /settings`, add `aiBudget` and `aiCost`.
- Modify: `backend/routes/ai.js` (the budget gate in `POST /generations`, after the `aiPaused` check)
- Modify: `backend/utils/admin.js` (`buildAttention` budget item)
- Modify: `backend/utils/alerts.js` (`systemAlerts` passes the budget)
- Test: `backend/test/billing.test.js`, `backend/test/admin.test.js`, `backend/test/admin-utils.test.js`, `backend/test/alerts.test.js`

**Interfaces:**
- Produces:
  - `ApiUsage.monthCalls(month: 'YYYY-MM') -> Promise<{ vlm, llm, image, ikea }>`. It counts rows with `ok: true` and `cached: { $ne: true }` in `monthRange(month)`, the same match as today's local `monthCalls`; only the argument becomes a month string, not `now`.
  - `AppSettings.current()` now includes `aiBudget` (`null` by default).
  - `GET`/`PATCH /api/admin/settings` returns `settings.aiBudget` and a top-level `aiCost` (this month's `estimateCost`).
  - `buildAttention({ ..., aiCost = 0, aiBudget = null })`.

- [ ] **Step 1: Write the failing tests**
  - billing.test.js: stub `ApiUsage.aggregate` to return `[{ _id: 'image', n: 100 }]`, which is $4.50.
    - `generations is blocked with ai_budget once the budget is reached`: with `settings = { aiBudget: 4.5 }`, the status is 503, `body.code === 'ai_budget'`, the body has no `4.5` anywhere (`JSON.stringify` check), and nothing is created.
    - `generations runs under the budget`: with `aiBudget: 4.51`, the status is 201.
    - `generations ignores a budget that is off`: with `aiBudget: null`, the status is 201 and `ApiUsage.aggregate` is not called.
    - `admins are blocked by the budget too`: with `role = 'admin'` and `aiBudget: 1`, the status is 503.
  - admin.test.js:
    - `PATCH /settings validates aiBudget`: `'10'`, `0`, `-1`, `10.005` and `1000.01` each give 400.
    - `10` saves 10 and audits `'AI budget set to $10.00'`.
    - `null` saves null and audits `'AI budget off'`.
    - `GET /settings` returns `settings.aiBudget` and `aiCost`.
  - admin-utils.test.js:
    - `budget item: none when off or under 80%`.
    - `budget item: warning at 80%`: with `aiCost: 8.4, aiBudget: 10`, the level is `'warning'` and the title is `'AI budget at 84%'`.
    - `budget item: critical at 100%`: with `aiCost: 10, aiBudget: 10`, the level is `'critical'`, the title is `'AI budget reached'`, and the body contains the next month's first day (`now: new Date('2026-12-08T04:00:00Z')` gives `'1 Jan'`).
  - alerts.test.js: `systemAlerts includes the budget item` when `AppSettings.current` returns `aiBudget: 1` and the calls cost more.

- [ ] **Step 2: Run** `cd backend && npm test`. Expected: the new tests FAIL.

- [ ] **Step 3: Implement**
  - **Schema:** `aiBudget: { type: Number, default: null, min: 0.01, max: 1000 }`.
  - **PATCH validation:** `null` is OK. Otherwise the value must be `typeof === 'number'`, finite, and between 0.01 and 1000, with `Math.abs(v * 100 - Math.round(v * 100)) < 1e-6`. On failure, return 400 `'aiBudget must be empty or an amount from 0.01 to 1000'`.
  - **Audit text:** `` `AI budget set to $${v.toFixed(2)}` `` / `'AI budget off'`.
  - **Gate:** `if (settings.aiBudget != null && estimateCost(await ApiUsage.monthCalls(klMonth())) >= settings.aiBudget)`. Add the comment `// ponytail: not atomic; designs already running can pass the budget by a few cents.`
  - **Attention item:**
    - Work out `pct = Math.floor(aiCost / aiBudget * 100)`.
    - Body at ≥80%: `` `$${aiCost.toFixed(2)} of $${aiBudget.toFixed(2)} estimated this month.` ``
    - Body at ≥100%: `` `New designs are blocked until ${shortDate(monthRange(klMonth(now)).end)} or until the budget is raised.` ``
    - `meta: 'Settings'`.
  - `/stats` and `systemAlerts` both pass `aiCost: estimateCost(calls), aiBudget: settings.aiBudget`. `systemAlerts` reads `AppSettings.current()` and `ApiUsage.monthCalls`.

- [ ] **Step 4: Run** `cd backend && npm test`. Expected: all pass (167 before this task, plus the new tests).

- [ ] **Step 5: Commit** with the message `feat(admin): monthly AI budget blocks new designs once reached`.

### Task 2: Backend: `GET /api/admin/report`

**Files:**
- Modify: `backend/utils/admin.js` (pure helpers, exported)
- Modify: `backend/routes/admin.js` (the route, in a `// ---- Report ----` section)
- Test: `backend/test/admin-utils.test.js`, `backend/test/admin.test.js`

**Interfaces:**
- Consumes: `ApiUsage.monthCalls` (Task 1), `estimateCost`, `COST`, `monthRange`, `klMonth`, `lastMonths`, `klDay`.
- Produces:
  - `activityKept(month, now) -> boolean`: true when `monthRange(month).start >= now - 90 days`.
  - `monthDays(month, now) -> string[]`: the KL dates of the month, stopping at today for the current month.
  - `dailyActive(rows: [{ _id: 'YYYY-MM-DD', n }], days: string[]) -> { daily: [{ date, n }], avg: number | null }`: 0 for missing days; `avg` is rounded to 1 decimal and is `null` when `days` is empty.
- The response JSON, which Task 4 reads:
  ```
  { month, generatedAt,
    current:  { newUsers, activeUsers|null, avgDailyActive|null, designs, cost, likedPct|null },
    previous: { …same keys, for lastMonths(month, 2)[0] },
    daily: [{ date, n }] | [],
    ai: { calls: { vlm, llm, image, ikea }, cost: { vlm, llm, image, ikea }, total, okRate|null, avgMs|null },
    ratings: { rated, up, down, feedbackCount, feedbackAvg|null, support, supportResolved, topStyle: { name, n }|null },
    budget: { amount, pct }|null }
  ```

- [ ] **Step 1: Write the failing tests**
  - admin-utils.test.js:
    - `monthDays stops at today in the current month`: `('2026-12', new Date('2026-12-08T04:00:00Z'))` gives 8 dates ending `'2026-12-08'`.
    - `monthDays` for `'2026-11'` gives 30 dates.
    - `monthDays` for `'2024-02'` gives 29 dates.
    - `dailyActive fills gaps and averages`: rows `[{_id:'2026-11-02', n:4}]` over 3 days give `daily[0].n === 0` and `avg === 1.3`.
    - `activityKept is false for a month that starts more than 90 days back`.
  - admin.test.js, with every model stubbed to empty results as `/stats` tests do:
    - `report rejects a bad or future month`: `abc`, `2026-13` and next month each give 400.
    - `report on an empty month has nulls, not NaN`: `likedPct`, `feedbackAvg`, `topStyle`, `okRate` and `avgMs` are `null`, `budget` is `null`, and `daily` holds the month's days, each with `n: 0`.
    - `report of January compares with December`: `?month=2026-01`. Assert that one stubbed `User.countDocuments` call had `createdAt.$gte` equal to `monthRange('2025-12').start`.
    - `report leaves admins out`: `User.find({ role: 'admin' }).distinct` returns `[ADMIN_ID]`. Assert that the `AppEvent.aggregate` `$match.userId.$nin` contains it, and that the `User.countDocuments` filters have `role: { $ne: 'admin' }`.
    - `report of an old month has no activity`: `?month=2026-01` with today in 2026-12 gives `current.activeUsers === null` and `daily` equal to `[]`.

- [ ] **Step 2: Run** `cd backend && npm test`. Expected: the new tests FAIL.

- [ ] **Step 3: Implement the helpers, then `router.get('/report', …)`**
  - **Validation:** the month defaults to `klMonth()`. When `monthRange(month)` is null or `month > klMonth()`, return 400 `'month must be YYYY-MM, not in the future'`.
  - **Per-month summary:** a local `async function monthSummary(month, adminIds, now)`. Each query is limited to `monthRange(month)`:
    - `newUsers`: `User.countDocuments({ role: { $ne: 'admin' }, createdAt })`.
    - Active users: `AppEvent.aggregate`, with `$match { type: 'active', userId: { $nin: adminIds } }`, then `$group { _id: { day: klDay, userId } }`, then `$group { _id: '$_id.day', n }`. This is the same pipeline as `/app-activity/summary`. Run it only when `activityKept`.
      - `activeUsers`: a second `$group` of distinct `userId` over the month. Alternatively, use `AppEvent.distinct('userId', …)` and take its length.
    - `designs`: `Generation.countDocuments({ kind: 'design', status: 'counted', createdAt })`.
    - `cost`: `estimateCost(await ApiUsage.monthCalls(month))`.
    - `likedPct`: `Design.aggregate` on `rating.ratedAt` in the month, grouped by `rating.value`.
  - **Current month only:**
    - `ai.okRate` and `ai.avgMs` come from one `ApiUsage.aggregate`, matching `backfilled: { $ne: true }, cached: { $ne: true }` and grouping to `n`, `ok` and `ms`. The same rounding as `/usage`.
    - `ai.cost[kind]` is `Math.round(COST[kind] * calls[kind] * 100) / 100`.
    - `ratings`:
      - Feedback `countDocuments` and an average from a `$group`, both over `createdAt` in the month.
      - `SupportMessage.countDocuments` over the month, and the same with `resolvedAt: { $ne: null }`.
      - `topStyle`: the top `Design.style` of designs created in the month, from one `$group`, `$sort`, `$limit: 1`.
    - `budget`: `null` when `aiBudget` is null. Otherwise `{ amount, pct: Math.floor(current.cost / amount * 100) }`.
  - Run independent queries in `Promise.all`.

- [ ] **Step 4: Run** `cd backend && npm test`. Expected: all pass.

- [ ] **Step 5: Commit** with the message `feat(admin): GET /report gives a month's numbers and the month before`.

### Task 3: Console: Settings "Monthly AI budget" card

**Files:**
- Modify: `lib/admin/screens/settings_screen.dart`
- Test: `test/admin/generations_settings_test.dart`

**Interfaces:**
- Consumes: `GET`/`PATCH /api/admin/settings` with `settings.aiBudget` (num or null) and the top-level `aiCost` (num), from Task 1.

- [ ] **Step 1: Write the failing widget tests** (same `pumpAdmin` + `MockClient` style as the existing settings tests):
  - `settings: budget card shows use and saves an amount`:
    - Load with `aiBudget: 10, aiCost: 5.29`. Expect the text `'$5.29 of $10.00 used this month (53%)'` and one `LinearProgressIndicator`.
    - Enter `12.5` in the field labelled `'Monthly AI budget (USD)'` and tap `'Save budget'`. The PATCH body is `{'aiBudget': 12.5}`.
  - `settings: clearing the budget sends null`: tap `'Turn off'`, and the PATCH body is `{'aiBudget': null}`.
  - `settings: budget off says designs are never blocked`: with `aiBudget: null`, expect `'No budget set: designs are never blocked for cost.'`.
  - `settings: a bad amount is not sent`: entering `abc` and saving shows the snack `'Enter an amount like 10 or 12.50'` and sends no PATCH.

- [ ] **Step 2: Run** `flutter test test/admin/generations_settings_test.dart`. Expected: FAIL.

- [ ] **Step 3: Implement**
  - Add a new `AdminCard` after "AI designs", titled `'Monthly AI budget'`.
  - The field is an `AdminField` with a `TextEditingController`, filled in `_show` with the budget to 2 decimals, or empty.
  - Below it go the used line and a `LinearProgressIndicator(value: min(1, cost / budget))`, coloured `ForgeColors.danger` at ≥100% and olive otherwise. When the budget is off, show the off line instead.
  - Buttons: the `PillButton`s `'Save budget'` and `'Turn off'`. Turn off shows only when a budget is set.
  - Add the muted line `'Estimated cost, the same as API usage. When it reaches the budget, new designs are blocked until the 1st of next month.'`
  - The Alert emails card's rule list gains `DetailLine('AI budget', '80% used')`.

- [ ] **Step 4: Run** `flutter test test/admin/ && flutter analyze`. Expected: all pass, analyze clean.

- [ ] **Step 5: Commit** with the message `feat(admin): Settings card for the monthly AI budget`.

### Task 4: Console: report PDF, download, Overview button

**Files:**
- Create: `lib/admin/report_pdf.dart`
- Create: `lib/admin/widgets/report_dialog.dart`
- Modify: `lib/admin/download_web.dart`, `lib/admin/download_stub.dart` (add `downloadBytes`)
- Modify: `lib/admin/screens/overview_screen.dart` (a header `PillButton`)
- Test: `test/admin/report_pdf_test.dart` (new), `test/admin/overview_screen_test.dart`

**Interfaces:**
- Consumes: the `/api/admin/report` JSON from Task 2; `DesignPdfFonts.load()` from lib/services/design_pdf.dart.
- Produces:
  - `String changeLabel(num? now, num? before, {bool points = false})`:
    - `'—'` when either value is null or `before == 0`.
    - Otherwise a signed whole-number percent, `'+50%'` / `'-12%'` / `'0%'`.
    - With `points`, signed points: `'+5 pts'`.
  - `List<String> reportMonths(DateTime now)`: 12 `'yyyy-MM'` strings, newest (`now`'s month) first.
  - `String reportFileName(String month) => 'forgeroom-report-$month.pdf'`.
  - `Future<Uint8List> buildReportPdf(Map<String, dynamic> report, {required DesignPdfFonts fonts})`.
  - `void downloadBytes(String filename, Uint8List bytes, {String mime})`. `downloadText` keeps its signature and calls it.
  - `Future<void> showReportDialog(BuildContext context, {DateTime? now})`.

- [ ] **Step 1: Write the failing tests**
  - report_pdf_test.dart, with `TestWidgetsFlutterBinding.ensureInitialized()` as in test/design_pdf_test.dart:
    - `changeLabel`: `(18, 12)` is `'+50%'`, `(5, 0)` is `'—'`, `(null, 3)` is `'—'`, `(88, 83, points: true)` is `'+5 pts'`, and `(9, 10)` is `'-10%'`.
    - `reportMonths(DateTime(2026, 1, 15))` starts `['2026-01', '2025-12', …]` and has length 12.
    - `reportFileName('2026-11')` is `'forgeroom-report-2026-11.pdf'`.
    - `buildReportPdf builds one page from a full report`: the bytes start with `%PDF`.
    - `buildReportPdf builds with nulls and no daily rows`: use the empty-month JSON from Task 2's test (`activeUsers: null`, `daily: []`, `topStyle: null`).
  - overview_screen_test.dart: `overview: Monthly report opens a month picker and asks for that month`. Tap `'Monthly report'`, then pick the second month in the dropdown and tap `'Download'`. The MockClient sees `GET /api/admin/report?month=<reportMonths(now)[1]>`. Pass `now`, and stub the response with the full JSON.

- [ ] **Step 2: Run** `flutter test test/admin/report_pdf_test.dart test/admin/overview_screen_test.dart`. Expected: FAIL.

- [ ] **Step 3: Implement** to mockup B (the "Formal" artboard). It is one `pw.Page` with `PdfPageFormat.a4` and margins of about 40 pt:
  - The header line `'ForgeRoom · Admin console'`.
  - The title `'Monthly Report: November 2026'` (`DateFormat('MMMM yyyy')`).
  - The line `'Period 1–30 November 2026 (Kuala Lumpur time). Generated <d MMMM yyyy, HH:mm>.'`, then a 2 pt rule.
  - **§1 Summary:** a table with columns `Measure | <Month> | <Prev month> | Change`. The rows are:
    - New users
    - Active users (month)
    - Average daily active users
    - Designs made
    - Estimated AI cost (USD), to 2 decimals
    - Designs liked, as %, with `points: true`

    A null value shows as `'—'`.
  - **§2 Daily active users:** bars as `pw.Container`s in a `pw.Row`, 120 pt tall at the peak, grey `PdfColors.grey600`, with day labels 1/8/15/22/last.
    - Caption: `'Figure 1. Distinct signed-in users per day, admins excluded. Peak: N users on D Month.'`
    - When `daily` is empty, show the line `'Daily activity is kept for 90 days only.'` instead.
  - **§3 AI usage and cost:** a table with columns `Call | Count | USD`. The rows are Room analysis (vlm), Design plan (llm), Render (image), IKEA search (ikea) and Total.
    - Then the line: `'Budget USD X; P% used. Success rate R%, average S s per call.'` Leave out any part that is null; when there is no budget, say `'No budget set.'`.
  - **§4 Ratings and feedback:** a two-column table with these rows:
    - Designs rated
    - Liked / disliked
    - App rating (N reviews), shown as `x.x / 5` or `'—'`
    - Support messages, shown as `'N (M resolved)'`
    - Most used style, shown as `'Name (n)'` or `'—'`
  - **Footer:** `'AI cost is estimated from fixed per-call rates and is not the provider\'s invoice.'` and `'Page 1 of 1'`.
  - **Dialog:** an `AlertDialog` titled `'Monthly report'`, with a `DropdownButton` over `reportMonths` shown as `MMMM yyyy`, and the buttons `'Cancel'` and `'Download'`.
    - Download shows a spinner on the button, calls `api.get('/api/admin/report', {'month': m})`, `buildReportPdf`, and `downloadBytes(reportFileName(m), bytes, mime: 'application/pdf')`, then closes.
    - On `AdminApiException`, show `showAdminSnack(context, e.message)`.
  - **Overview:** add `PillButton(label: 'Monthly report', style: PillStyle.outline, onPressed: () => showReportDialog(context, now: widget.now))` to the `AdminPageHeader.actions`.

- [ ] **Step 4: Run** `flutter test && flutter analyze`. Expected: all pass, analyze clean.

- [ ] **Step 5: Commit** with the message `feat(admin): monthly report PDF from the Overview`.

### Task 5: PR, deploy, live check (ask the user before each outward step)

- [ ] **Step 1:** Run `cd backend && npm test`, `flutter test` and `flutter analyze`, all green. Push the branch, then open the PR (`gh pr create`) with a body ending `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
- [ ] **Step 2:** With the user's OK: merge, deploy the backend, then the admin console (commands in memory forgeroom-deployment). Check that the live admin `main.dart.js` md5 matches the local build.
- [ ] **Step 3: Live check** with a temp admin token, approved by the user and deleted afterwards. It must not call `/api/ai` other than `/generations`.
  - `GET /api/admin/report` for this month gives 200 and the right keys; `?month=2027-05` gives 400.
  - Note this month's `aiCost` from `GET /settings`.
  - `PATCH aiBudget` to 0.01 (below the cost). If `aiCost` is 0 this month, skip the block check, rely on the tests, and say so; never spend tokens to raise the cost. Then call `POST /api/ai/generations` as a temp `@example.com` user and expect 503 `ai_budget`. The Overview shows "AI budget reached".
  - `PATCH aiBudget: null`. `POST /generations` gives 201. Release or delete that generation, then delete the temp user.
  - Download the PDF in the console (Playwright). Open it and look at it. Save a screenshot and the PDF to forgeroom-testers/fix-evidence/2026-12-08_admin-report-budget-live, then push.
- [ ] **Step 4:** Update the memory admin-report-budget-project.
