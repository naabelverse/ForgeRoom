# ForgeRoom Pro — Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Enforce the free (2 per KL month) and Pro (25 + carry-over per 30-day pass) design limits on the server, show them in the app and admin panel, and let an admin grant or end Pro — everything in the spec except Bayarcash.

**Architecture:** A `Generation` ticket (`POST /api/ai/generations`) gates every AI call through an `X-Generation-Id` header with atomic per-step counters. Pro is stored as dated `Payment` passes; the billing object is computed per request from passes and Generations. The app reads billing through `DesignFlowProvider`, which already holds per-user state.

**Tech Stack:** Node/Express/Mongoose (`node --test`, models stubbed, no Mongo in tests), Flutter (provider, intl, http `MockClient`).

**Spec:** `docs/superpowers/specs/2026-12-02-subscription-design.md`

## Global Constraints

- Free: quota **2**, window = current KL calendar month (`Asia/Kuala_Lumpur`, reuse `klMonth()` / `monthRange()` from `backend/utils/admin.js`). Only `plan: 'free'` Generations count.
- Pro: quota **25 + carryOver**, window = pass `[periodStart, periodEnd)`, **30 days**. Only `plan: 'pro'` Generations count.
- Admin (`role: 'admin'`): never blocked; Generations recorded with `plan: 'admin'`, never counted.
- Price string **`"9.90"`** (server constant). Admin grants: amount `"0.00"`, `source: 'admin'`, orderNumber `"AD" + _id`.
- Ticket lifetime **15 minutes**. Step limits: `vlm 1, llm 1, image 1, ikea 4`.
- 403 body for a bad ticket: `{ error, code: 'generation_invalid' }`. 402 body: `{ error, code: 'quota_exceeded', billing }`.
- Phase 1 has **no checkout**: `paymentsEnabled` and `canBuy` are always `false`; the paywall shows "Pro is coming soon".
- App copy is English. Dates in the app use `intl` `DateFormat('d MMM')` in device local time.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Work on branch `subscription`.

## Review Focus

1. **The ticket's status is written before the `/llm` response is sent.** If the client gets the plan first, its immediate `/ikea` call can hit a still-`reserved` ticket and get 403. Test in Task 4 (`ikea right after llm succeeds is allowed`).
2. **An old cached app (no header) hitting `/api/ai/*`** must get 403 `generation_invalid`, never 500, including a malformed id. Test in Task 4.
3. **A run started just before a pass ends** keeps `plan: 'pro'` and counts only against the old pass; it must not eat into the free 2. Test in Task 2 (`pro rows never count toward free`).
4. **Billing fails to load** (offline, 500) on the Input screen: the line is hidden and Generate stays enabled. Test in Task 7.
5. **Sign out, then a different user signs in on the same device**: the previous user's billing must not show. Test in Task 8.

---

### Task 1: Models and pure billing helpers

**Files:**
- Create: `backend/models/Generation.js`, `backend/models/Payment.js`, `backend/utils/billing.js`
- Modify: `backend/models/User.js` (add `proUntil: { type: Date, default: null }`)
- Test: `backend/test/billing-utils.test.js`

**Interfaces:**
- Produces (`backend/utils/billing.js`, pure, no Mongo):
  - Constants `FREE_QUOTA = 2`, `PRO_QUOTA = 25`, `PRICE = '9.90'`, `PASS_MS = 30 * 86400000`, `TICKET_MS = 15 * 60000`, `STEP_LIMITS = { vlm: 1, llm: 1, ikea: 4, image: 1 }`.
  - `freeWindow(now: Date) -> { start: Date, end: Date }` (the KL month containing `now`).
  - `usageFilter(userId, plan: 'free'|'pro', { start, end }, now: Date) -> object` — Mongo filter: `userId`, `plan`, `createdAt` in `[start, end)`, and `$or: [{status:'counted'}, {status:'reserved', createdAt: {$gte: now - TICKET_MS}}, {status:'reserved', vlmOk: true}]`.
  - `llmPlanOk(msg) -> boolean` — true only when `msg.stop_reason === 'end_turn'` and the joined `text` blocks contain a JSON object that parses (first `{` to last `}`, same as `LlmService._parseJsonDraft` in `lib/services/llm_service.dart`).
  - `toCents(amount: string|number) -> number|null` (`"9.9"` and `"9.90"` → 990; garbage → null). Used for revenue in Task 5 and the callback in Phase 2.
- Models:
  - `Generation`: `userId` (ObjectId, ref User, index), `status` enum `reserved|counted|released` default `reserved`, `steps: { vlm, llm, ikea, image }` Numbers default 0, `vlmOk` Boolean default false, `plan` enum `free|pro|admin` required; timestamps; index `{ userId: 1, createdAt: -1 }`.
  - `Payment`: fields exactly as spec §4 (`userId`, `orderNumber` unique, `amount` String, `status` enum `pending|paid|failed|cancelled`, `source` enum `fpx|admin|direct_debit`, `intentId`, `transactionId`, `exchangeReference`, `payerBankName`, `periodStart`, `periodEnd`, `carryOver` Number default 0, `grantedBy`); timestamps; index `{ userId: 1, status: 1, periodEnd: -1 }`.

- [ ] **Step 1: Write the failing tests** in `backend/test/billing-utils.test.js`:
  - `freeWindow rolls over at KL midnight on the 1st`: `freeWindow(new Date('2026-12-31T15:59:59Z'))` → start `2026-12-01T00:00:00+08:00`, end `2027-01-01T00:00:00+08:00`; `freeWindow(new Date('2026-12-31T16:00:00Z'))` → start `2027-01-01T00:00:00+08:00`.
  - `usageFilter counts counted, fresh reserved and vlmOk reserved only`: deepEqual the `$or` array for `now = 2026-12-02T10:00:00Z` (fresh cutoff `09:45:00Z`) and the `plan` field.
  - `llmPlanOk`: true for `{stop_reason:'end_turn', content:[{type:'text', text:'x {"title":"a"} y'}]}`; false for `max_tokens`, for `refusal`, for text `'{bad json'`, for no text block.
  - `toCents`: `'9.9'`→990, `'9.90'`→990, `9.9`→990, `'abc'`→null.
- [ ] **Step 2:** `cd backend && node --test test/billing-utils.test.js` → FAIL (module not found).
- [ ] **Step 3:** Implement the helpers and the two models; add `proUntil` to User.
- [ ] **Step 4:** `cd backend && npm test` → all PASS.
- [ ] **Step 5:** Commit `Add Generation and Payment models and billing helpers`.

---

### Task 2: Billing state, passes and the per-user lock

**Files:**
- Create: `backend/utils/plan.js`, `backend/utils/userLock.js`
- Test: `backend/test/plan.test.js`

**Interfaces:**
- Consumes: Task 1 helpers and models.
- Produces:
  - `withUserLock(userId, fn: () => Promise<T>) -> Promise<T>` (`userLock.js`): runs `fn` after any earlier call for the same user settles (promise chain in a `Map`, entry deleted when idle). Add `// ponytail: in-process lock, assumes one backend instance; switch to a Mongo transaction if Railway ever runs replicas.`
  - `activePass(userId, now) -> Payment|null`: `Payment.findOne({ userId, status: 'paid', periodStart: { $lte: now }, periodEnd: { $gt: now } }, null, { sort: { periodStart: -1 } })`.
  - `getBilling(user, now = new Date()) -> billing` (`plan.js`): the spec §2 object. Admin → `{ plan:'admin', quota:null, used:null, remaining:null, resetsAt:null, proUntil:null, ... }`. Pro → quota `PRO_QUOTA + pass.carryOver`, `resetsAt = proUntil = pass.periodEnd`. Free → quota 2, `resetsAt = freeWindow(now).end`, `proUntil: null`. `used = Generation.countDocuments(usageFilter(...))`, `remaining = max(0, quota - used)`. Always `price: PRICE, paymentsEnabled: false, canBuy: false`. `lastPayment` = latest `source: 'fpx'` Payment as `{ orderNumber, status, createdAt }` or `null` (`Payment.findOne({ userId, source: 'fpx' }, null, { sort: { createdAt: -1 } })`). Dates serialize as ISO strings.
  - `createPass(userId, { source, amount, grantedBy }, now = new Date()) -> Payment`: inside `withUserLock(userId)`: find `activePass`; `carryOver` = its remaining (quota minus `countDocuments(usageFilter(userId,'pro',pass window,now))`, floor 0) or 0; if a pass was active set its `periodEnd = now` (`Payment.updateOne`); create the new Payment with a pre-generated `_id` (`new mongoose.Types.ObjectId()`), `orderNumber = 'AD' + _id` for admin (Phase 2 passes the FPX order in), `status: 'paid'`, `periodStart = now`, `periodEnd = now + PASS_MS`, `carryOver`; then `User.updateOne({ _id: userId }, { proUntil: periodEnd })`.
  - `endPro(userId, now = new Date())`: `Payment.updateMany({ userId, status: 'paid', periodEnd: { $gt: now } }, { periodEnd: now })` and `User.updateOne(..., { proUntil: now })`. (Spec's "pass not yet started" case cannot occur: every pass starts now.)
- Tests stub model statics (`Generation.countDocuments`, `Payment.findOne`, `Payment.create`, `Payment.updateOne`, `Payment.updateMany`, `User.updateOne`) the same way `test/admin.test.js` stubs `User.findById`.

- [ ] **Step 1: Write the failing tests** in `backend/test/plan.test.js`:
  - `free user with one counted design: used 1, remaining 1, resetsAt next KL 1st` (assert the filter passed to `countDocuments` has `plan: 'free'`).
  - `pro rows never count toward free`: with no active pass, the filter's `plan` is `'free'` (so a `plan:'pro'` row created this month is excluded).
  - `pro user: quota 25 + carryOver, resetsAt = periodEnd` (pass with `carryOver: 3` → quota 28).
  - `admin: plan admin, remaining null, never queries Generation`.
  - `createPass with no active pass: carryOver 0, 30-day period, proUntil set`.
  - `createPass with an active pass and 3 left: carryOver 3, old pass periodEnd = now`.
  - `two createPass calls at once carry over once`: stubs keep passes in an array; run both with `Promise.all`; second pass `carryOver` = 25 (first pass's full quota, nothing used), first `carryOver` = 0.
  - `withUserLock serialises calls for one user and not across users`.
- [ ] **Step 2:** `node --test test/plan.test.js` → FAIL.
- [ ] **Step 3:** Implement `userLock.js` and `plan.js`.
- [ ] **Step 4:** `npm test` → PASS.
- [ ] **Step 5:** Commit `Compute billing from passes and Generations`.

---

### Task 3: `POST /api/ai/generations` and `GET /api/billing/me`

**Files:**
- Modify: `backend/routes/ai.js`, `backend/server.js`
- Create: `backend/routes/billing.js`
- Test: `backend/test/billing.test.js` (new; same harness as `api.test.js`: env cleared, `User.findById` stubbed, app on port 0)

**Interfaces:**
- Consumes: `getBilling`, `withUserLock` (Task 2).
- Produces:
  - `POST /api/ai/generations` → inside `withUserLock(req.userId)`: `billing = getBilling(req.user)`; if `billing.plan !== 'admin' && billing.remaining <= 0` → 402 `{ error: 'No designs left', code: 'quota_exceeded', billing }`; else `Generation.create({ userId, plan: billing.plan })` → 201 `{ generationId, billing }` where `billing` is recomputed after the create (so `remaining` already reflects this run).
  - `GET /api/billing/me` → 200 `{ ...billing, payments }`, `payments` = the user's last 5 Payments (`orderNumber, amount, status, source, createdAt, periodEnd`), newest first. *(My call: payments ride along here so Profile needs one request.)*
  - `server.js`: `app.use('/api/billing', authRequired, billingRoutes)`. Phase 2 adds the public callback/return routes above that line.

- [ ] **Step 1: Write the failing tests** in `backend/test/billing.test.js`:
  - `generations returns 201 with an id while designs are left` (stub count 1 → 201, `billing.remaining` 0 after the create).
  - `generations returns 402 quota_exceeded at 0` (count 2; body `code` and `billing.remaining === 0`; `Generation.create` not called).
  - `admin always gets 201 and a plan admin row`.
  - `two parallel generations with one slot left: exactly one 201` (stub `create` pushes into an array, `countDocuments` returns its length + 1).
  - `billing/me returns the billing object and up to 5 payments`; `billing/me requires a token` (401).
- [ ] **Step 2:** `node --test test/billing.test.js` → FAIL.
- [ ] **Step 3:** Implement the two routes and mount billing.
- [ ] **Step 4:** `npm test` → PASS.
- [ ] **Step 5:** Commit `Add generation tickets and billing endpoint`.

---

### Task 4: Ticket check on the four AI routes

**Files:**
- Modify: `backend/routes/ai.js`
- Test: `backend/test/billing.test.js` (extend), `backend/test/api.test.js` (existing AI tests now send a valid ticket)

**Interfaces:**
- Consumes: `STEP_LIMITS`, `TICKET_MS`, `llmPlanOk` (Task 1).
- Produces:
  - `ticket(kind)` middleware: reads `X-Generation-Id`; not a 24-hex id → 403. Then one atomic `Generation.findOneAndUpdate(filter, { $inc: { ['steps.' + kind]: 1 } }, { new: true })` where `filter = { _id, userId: req.userId, createdAt: { $gt: now - TICKET_MS }, ['steps.' + kind]: { $lt: STEP_LIMITS[kind] }, ...order }` and `order` is `{ status: 'reserved', 'steps.llm': 0 }` for vlm, `{ status: 'reserved' }` for llm, `{ status: 'counted' }` for ikea and image. `null` → 403 `{ error: 'This design session expired. Please close and reopen the app.', code: 'generation_invalid' }`. Sets `req.generation`.
  - Mounted on `/vlm`, `/llm`, `/image`, `/ikea` **after** body validation (a 400 must not burn a step).
  - `askClaude(req, kind, messages) -> { status, body }`: no longer writes the response; the route updates the ticket, **then** sends `res.status(status).json(body)`. Outcome rules: `/llm` 200 and `llmPlanOk(body)` → `status: 'counted'`, any other result → `'released'`; `/vlm` 200 → `vlmOk: true`, 503 → no change, anything else → `'released'`. A thrown non-API error releases the ticket, then goes to `next(err)`.
  - Test seam: `routes/ai.js` exports `router.__setClient(fake)` to replace the Anthropic client (only seam added).
- Test helper: a `Generation` stub that keeps rows in a `Map` and implements `findOneAndUpdate` for the filter shapes above (match `_id`, `userId`, `status`, `steps.*` `$lt`, `createdAt` `$gt`) and `updateOne`.

- [ ] **Step 1: Write the failing tests** (in `billing.test.js`):
  - `AI routes without a ticket or with a malformed id return 403 generation_invalid` (all four routes, no header and `X-Generation-Id: nope`).
  - `another user's ticket is rejected`; `a ticket older than 15 minutes is rejected`.
  - `ikea and image before llm is counted are rejected`.
  - `llm 503 releases the ticket; vlm 503 leaves it reserved so llm still runs` (no AI key in tests).
  - `llm success with a parseable plan counts the ticket; a second llm is rejected` — fake client returns `{ stop_reason: 'end_turn', content: [{ type: 'text', text: '{"title":"t"}' }], usage: {} }`.
  - `llm end_turn with bad JSON releases the ticket`.
  - `ikea right after llm succeeds is allowed` (status written before the reply).
  - `a fifth ikea call is rejected`; `vlm after llm is rejected`.
- [ ] **Step 2:** Update `api.test.js` AI tests to create a ticket first (same `Generation` stub) and keep their 400/503 assertions. Run `npm test` → new tests FAIL.
- [ ] **Step 3:** Implement `ticket(kind)` and the `askClaude` change.
- [ ] **Step 4:** `npm test` → PASS.
- [ ] **Step 5:** Commit `Require a generation ticket on AI calls`.

---

### Task 5: Account deletion and admin endpoints

**Files:**
- Modify: `backend/utils/deleteAccount.js`, `backend/routes/admin.js`
- Test: `backend/test/admin.test.js`, `backend/test/api.test.js` (delete-account test)

**Interfaces:**
- Consumes: `getBilling`, `createPass`, `endPro` (Task 2), `toCents` (Task 1).
- Produces:
  - `deleteAccount`: also `Generation.deleteMany({ userId })` and `Payment.updateMany({ userId }, { $unset: { userId: 1 } })`.
  - `GET /api/admin/users` items already carry `proUntil` (the select is `-passwordHash -__v`); confirm it in a test.
  - `GET /api/admin/users/:id` adds `billing` (`getBilling(user)`) and `payments` (last 50).
  - `POST /api/admin/users/:id/pro` → `createPass(id, { source: 'admin', amount: '0.00', grantedBy: req.userId })` → 201 `{ payment, billing }`; audit `user.grant_pro` with summary `"Granted 30 days Pro to <email>"`. 400 for an admin target (admins are never blocked).
  - `DELETE /api/admin/users/:id/pro` → `endPro(id)` → 200 `{ billing }`; audit `user.end_pro`.
  - `GET /api/admin/payments?status=&page=&limit=` → `{ items, total, page, limit, revenueThisMonth }` using `pageParams` and the existing `list()` helper with `populate userId name email`; `revenueThisMonth` = sum of `toCents(amount)` for `status: 'paid', source: 'fpx'` with `createdAt` in `monthRange(klMonth())`, formatted `"0.00"`. Each item gains `abandoned: status === 'pending' && createdAt < now - 1h`.
  - `GET /api/admin/stats` `kpis.proUsers` = `User.countDocuments({ proUntil: { $gt: now } })`.
  - `GET /api/admin/system` gains `bayarcash: 'sandbox' | 'production' | 'not configured'` (configured when `BAYARCASH_API_TOKEN`, `BAYARCASH_SECRET_KEY` and `BAYARCASH_PORTAL_KEY` are all set; mode from `BAYARCASH_ENV`, default sandbox). Never a key value.

- [ ] **Step 1: Write the failing tests** in `admin.test.js`: `grant pro creates an admin pass and audits it`; `grant pro refuses an admin target`; `end pro cuts passes to now and audits it`; `payments lists with abandoned flag and this month's revenue`; `system reports bayarcash not configured with no env`. In `api.test.js` extend the delete-account test: Generations deleted, Payments unlinked.
- [ ] **Step 2:** `npm test` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `npm test` → PASS.
- [ ] **Step 5:** Commit `Admin Pro grants, payments list, and account cleanup`.

---

### Task 6: App — BillingService and the ticketed pipeline

**Files:**
- Create: `lib/models/billing.dart`, `lib/services/billing_service.dart`
- Modify: `lib/services/auth_service.dart`, `lib/providers/design_flow_provider.dart`
- Test: `test/design_pipeline_demo_test.dart` (update), `test/billing_service_test.dart` (new)

**Interfaces:**
- Produces:
  - `class Billing { String plan; int? quota; int? used; int? remaining; DateTime? resetsAt; DateTime? proUntil; String price; bool paymentsEnabled; bool canBuy; List<PaymentEntry> payments; factory Billing.fromJson(Map<String, dynamic>); bool get isPro; bool get isAdmin; bool get isOut => remaining == 0; }` and `class PaymentEntry { String amount; String status; String source; DateTime createdAt; }` (`lib/models/billing.dart`). Dates parsed with `DateTime.parse(...).toLocal()`.
  - `class QuotaExceeded implements Exception { final Billing billing; }`.
  - `BillingService(AuthService auth)`: `Future<Billing> me()` (GET `/api/billing/me`); `Future<String> startGeneration()` (POST `/api/ai/generations`; 201 → `generationId`; 402 → throws `QuotaExceeded(Billing.fromJson(body['billing']))`; other → throws `Exception(body['error'])`).
  - `AuthService.generationId` (`String?` field): when set, `authHeaders()` adds `'X-Generation-Id': generationId`. *(Builder's call per spec: one field instead of a parameter on four services, so existing service fakes keep their signatures.)*
  - `DesignFlowProvider`: constructor gains `BillingService? billing` (default `BillingService(auth)`); new field `Billing? billingState`; `Future<void> refreshBilling()` (sets `billingState`, sets it to `null` on any error, notifies); `void clearBilling()`; new enum value `DesignFlowStage.quotaExceeded`. `runDesignPipeline` first calls `billing.startGeneration()` and sets `auth.generationId`; on `QuotaExceeded e` → `billingState = e.billing`, `stage = quotaExceeded`, return. A `finally` clears `auth.generationId` and calls `refreshBilling()` (unawaited).
  - A 403 `generation_invalid` from an AI call shows the server's message ("Please close and reopen the app"). The services already surface `body['error']`; verify, add code only if they don't.

- [ ] **Step 1: Write the failing tests:**
  - `billing_service_test.dart`: `startGeneration returns the id on 201`; `startGeneration throws QuotaExceeded with billing on 402`; `me parses plan, quota, dates and payments`.
  - `design_pipeline_demo_test.dart`: the `MockClient` answers `POST /api/ai/generations` with 201 `{"generationId":"g1","billing":{...}}` and asserts every `/api/ai/vlm|llm` request carries `X-Generation-Id: g1`; new test `a 402 from generations ends in quotaExceeded with no AI call`.
- [ ] **Step 2:** `flutter test test/billing_service_test.dart test/design_pipeline_demo_test.dart` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` → all PASS (the other files that build `DesignFlowProvider` don't run the pipeline, so they need no fake).
- [ ] **Step 5:** Commit `Start each design with a generation ticket`.

---

### Task 7: App — quota line, paywall, loading screen

**Files:**
- Create: `lib/widgets/paywall_sheet.dart`
- Modify: `lib/screens/input_screen.dart` (`_submit` ~line 142, Generate button ~line 279), `lib/screens/loading_screen.dart`
- Test: `test/paywall_test.dart` (new)

**Interfaces:**
- Consumes: `Billing`, `DesignFlowProvider.refreshBilling/billingState`, `DesignFlowStage.quotaExceeded` (Task 6).
- Produces: `Future<void> showPaywall(BuildContext context, Billing billing)`; `String quotaLine(Billing b)` (top-level in `paywall_sheet.dart`, testable without a screen).

Exact copy (`d MMM` dates):
- `quotaLine`: free left → `"1 of 2 free designs left this month"`; Pro left → `"18 of 25 designs left · Pro until 2 Jan"`; free at 0 → `"No free designs left. Resets 1 Jan"`; Pro at 0 → `"No designs left in this pass. Pro until 2 Jan"`; admin → `""` (line hidden).
- Paywall title: free at 0 → `"You've used your 2 free designs this month"`; Pro at 0 → `"You've used all {quota} designs in this pass"`; otherwise `"ForgeRoom Pro"`.
- Body: `"ForgeRoom Pro"`, `"RM{price} / 30 days"`, `"· 25 designs"`, `"· Pay once with FPX, no auto-renew"`; Pro adds the hint `"Starts today · your {remaining} designs left carry over"`.
- Phase 1 (`canBuy` false): free → `"Pro is coming soon"`; Pro → `"New passes aren't available right now. Your pass ends on {d MMM}."` Then a `"Maybe later"` text button that closes the sheet; free adds `"Free designs reset {d MMM}"`. Style with the existing `ForgeColors` / `ForgeType` / `ForgeButton`, like the other bottom sheets in `lib/widgets`.

Behaviour:
- Input screen calls `refreshBilling()` in `initState` (next to `loadDefaultStyle`). The line sits under the Generate button; hidden when `billingState == null` or the line is empty.
- `_submit`: when `billingState?.isOut == true` → `showPaywall` and return (no navigation, no request).
- Loading screen: on `stage == quotaExceeded` (handled once, like `_handledDone`) → `Navigator.pop`, then `showPaywall` from the Input screen's context with `flow.billingState!`.

- [ ] **Step 1: Write the failing tests** in `test/paywall_test.dart`: `quotaLine` for free 1 left, Pro 18 of 25, free 0, admin; `paywall at free 0 shows the title and Pro is coming soon`; `Generate at 0 opens the paywall and does not navigate` (pump `InputScreen` with a provider whose `billingState` is free 0 and valid form input); `billing failed to load: no line, Generate enabled`.
- [ ] **Step 2:** `flutter test test/paywall_test.dart` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` → PASS (`test/loading_screen_test.dart` included).
- [ ] **Step 5:** Commit `Show the design quota and paywall`.

---

### Task 8: App — Profile Plan section and sign-out

**Files:**
- Modify: `lib/screens/profile_screen.dart` (new section above the settings rows that start with "Notifications", ~line 149; `_logout` ~line 80)
- Test: `test/profile_plan_test.dart` (new)

**Interfaces:**
- Consumes: `billingState`, `refreshBilling`, `clearBilling`, `showPaywall`.

Content: section label "Plan"; plan name (`Free` / `Pro` / `Admin`); usage `"1 of 2 used this month"` (free) or `"3 of 25 used · until 2 Jan"` (Pro); button `"Upgrade to Pro"` (free) or `"Add 30 days"` (Pro) that opens `showPaywall`; up to 5 payments as rows `"{d MMM yyyy} · RM{amount} · {Paid|Pending|Failed|Cancelled|Granted}"` (`Granted` when `source == 'admin'`). Admins see only the plan name. Profile calls `refreshBilling()` when it opens.

Sign-out: `_logout` (and the delete-account path that clears `history`) also calls `clearBilling()`.

- [ ] **Step 1: Write the failing tests:** `free plan shows usage and Upgrade to Pro`; `pro plan shows Add 30 days and the payment rows`; `sign out clears billing` (after the `_logout` flow, `billingState` is null).
- [ ] **Step 2:** `flutter test test/profile_plan_test.dart` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` → PASS.
- [ ] **Step 5:** Commit `Add the Plan section to Profile`.

---

### Task 9: Admin panel — plan, Pro controls, payments

**Files:**
- Modify: `lib/admin/screens/users_screen.dart` (Plan column next to `Role` ~line 217; Grant/End buttons next to "Suspend account" ~line 267), `lib/admin/screens/overview_screen.dart` (Pro users card), `lib/admin/screens/system_screen.dart` (Bayarcash line), `lib/admin/widgets/admin_shell.dart` (`AdminSection.payments` after `usage`), `lib/admin_main.dart` (route it)
- Create: `lib/admin/screens/payments_screen.dart`
- Test: `test/admin/users_screen_test.dart`, `test/admin/payments_screen_test.dart` (new), `test/admin/system_screen_test.dart`

**Interfaces:**
- Consumes: Task 5 endpoints via `AdminApi.get/post/delete`.
- Plan column: `Admin` for `role == 'admin'`, `Pro until {d MMM}` when `proUntil` is in the future, else `Free`.
- User detail: plan and this window's usage from `billing`; `"Grant 30 days Pro"` (confirm dialog → `POST /users/:id/pro`) and, when Pro, `"End Pro"` (confirm → `DELETE /users/:id/pro`); a payments list.
- Payments screen: `AdminTable` with Date, User, Amount, Status (`Abandoned` chip when `abandoned`), Source, Bank, Order; status filter (`All, paid, pending, failed, cancelled`); headline `"RM{revenueThisMonth} paid this month"`. Follow the `users_screen.dart` patterns (`PagedList`).

- [ ] **Step 1: Write the failing tests:** users table shows `Free` / `Pro until …` / `Admin`; Grant sends `POST /api/admin/users/<id>/pro`; payments screen renders a row with an `Abandoned` chip and the revenue headline; system screen shows `Bayarcash: not configured`. Use the fakes in `test/admin/admin_test_utils.dart`.
- [ ] **Step 2:** `flutter test test/admin` → FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `flutter test` → PASS.
- [ ] **Step 5:** Commit `Admin panel: plans, Pro grants and payments`.

---

### Task 10: Legal text

**Files:**
- Modify: `lib/widgets/legal_content.dart`
- Test: `test/legal_pro_test.dart` (new); existing `test/google_terms_note_test.dart` still passes.

Terms gains a `LegalSectionCard` "ForgeRoom Pro": RM9.90 for 30 days and 25 designs; a one-off FPX payment with no auto-renew; buying again starts a new 30-day pass today and carries over unused designs; free accounts get 2 designs per calendar month (Malaysia time); refund policy, verbatim: "No refunds for used passes. Contact support@naabel.com within 7 days if a payment did not activate Pro." Privacy names Bayarcash as the payment processor and says payment records are kept after account deletion, unlinked from the account; fix the existing deletion sentence to match. `legalLastUpdated` is already `'December 2026'`; leave it.

Public access: the register screen already opens this content before sign-in (`lib/screens/register_screen.dart` imports `legal_content.dart`). Confirm by opening it signed out; no new route.

- [ ] **Step 1:** Write `legal_pro_test.dart`: the legal view contains `"No refunds for used passes"` and `"Bayarcash"`. Run → FAIL.
- [ ] **Step 2:** Edit the text. `flutter test` → PASS.
- [ ] **Step 3:** Commit `Add Pro terms, refund policy and Bayarcash to legal text`.

---

### Task 11: Verify end to end and ship

- [ ] **Step 1:** `cd backend && npm test`, then `flutter test` and `flutter analyze` → all clean.
- [ ] **Step 2:** Local run (memory "Local web screenshots"): register a throwaway user, make 2 designs, confirm the line goes 2 → 1 → 0 and the third tap opens the paywall; grant Pro from the admin panel, confirm "25 of 25 designs left · Pro until …"; End Pro; confirm Free again. Delete the throwaway user.
- [ ] **Step 3:** Confirm in the browser that the `X-Generation-Id` header passes the CORS preflight (spec §1).
- [ ] **Step 4:** Push the branch and open a PR. **Ask the user before merging and before redeploying** (Railway web, api and admin, memory "ForgeRoom deployment"). Old cached PWAs get 403 until reload, by design.
- [ ] **Step 5:** Update the live-pipeline memory: the harness must call `POST /api/ai/generations` first, and the test user needs an admin Pro grant after 2 runs.
