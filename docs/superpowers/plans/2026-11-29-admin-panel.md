# ForgeRoom Admin Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A Flutter-web admin console at `admin.forgeroom.naabel.com`, backed by new admin-only `/api/admin/*` routes on the existing Express backend.

**Architecture:** The backend gains `role`/`status` on `User`, an `adminRequired` middleware, `ApiUsage` + `AuditLog` models and one `routes/admin.js` router. Pure logic (cost, CSV, attention list, image-id parsing, paging) lives in `backend/utils/admin.js` so it is unit-testable without Mongo. The Flutter admin app is a second entry point (`lib/admin_main.dart`) in the same project, with its code under `lib/admin/`, sharing `theme.dart`.

**Tech Stack:** Node + Express 4 + Mongoose 8, `node --test`; Flutter 3.19+ web, `provider`, `http`, `shared_preferences`; one new dependency, `flutter_svg`, for the brand mark only.

**Spec:** `docs/superpowers/specs/2026-11-29-admin-panel-design.md` — read it alongside this plan. Visual reference: https://claude.ai/artifact/YY8jTExoXph4brjrLDTGuC (R1 Overview, R2 Needs attention, R3 Users).

## Global Constraints

- Backward compatible with the deployed mobile PWA: no existing route changes its success response shape.
- Every `/api/admin/*` route sits behind `adminRequired` (DB role `admin` + status `active`).
- Every admin write writes one `AuditLog` row.
- An admin cannot suspend, delete or demote themselves; the last active admin cannot be demoted, suspended or deleted.
- Secrets are never returned: `/system` returns booleans only.
- Cost constants (USD per call): `vlm 0.0175`, `llm 0.0175`, `image 0.045`, `ikea 0`. `IKEA_MONTHLY_QUOTA = 250`. `ANTHROPIC_KEY_EXPIRES = '2027-01-31'`.
- List endpoints return `{ items, total, page, limit }`; default `limit` 20, max 100.
- Palette and fonts only from `lib/utils/theme.dart`. State colours: warning `#FBEBD3`/`#7A4E08`, critical `#F6DCD8`/`#8F1C12`, ok `#E4E8D6`/`#3F4A26`. No violet.
- Sidebar groups exactly: **Monitor** (Overview, API usage, System status), **Manage** (Users, Designs, Announcements, Feedback), **Security** (Activity log, Admins).
- Brand block: house-mark SVG on a 34 px `#2B211A` tile, "ForgeRoom" in Young Serif, "ADMIN CONSOLE" under it (10 px, weight 600, letter-spacing 0.18em, `#6E5F52`).
- Press feedback: scale 0.97 over 160 ms, curve `Cubic(0.23, 1, 0.32, 1)`; no animation over 300 ms except dialogs.
- UI copy in English. Primary touch targets ≥ 44 px.
- Admin session stored under `forge_admin_token` / `forge_admin_user`, never the app's `forge_auth_*` keys.
- Dates are grouped in `Asia/Kuala_Lumpur`.

## Review Focus

1. **Suspended user's live session** — a user suspended mid-session gets `403 { error: 'Account suspended' }` on the next authed call, not a 500. (Task 1 test.)
2. **Malformed ids and paging params** — `/api/admin/users/not-an-id` → 404; `page=-3`, `limit=9999` clamp to `1` / `100`. (Task 4 tests.)
3. **Usage logging must never break AI calls** — when `ApiUsage.create` rejects, `/api/ai/*` still answers as before. (Task 3 test.)
4. **CSV commas and formula injection** — a name like `Tan, Daniel` or `=HYPERLINK(1)` exports safely: quoted, and a leading `= + - @` is prefixed with `'`. (Task 6 test.)
5. **Non-admin opening the admin app** — a valid non-admin login shows "This account isn't an admin." and stores nothing. (Task 7 test.)

---

### Task 1: User role/status and suspension enforcement

**Files:**
- Modify: `backend/models/User.js`, `backend/middleware/auth.js`, `backend/routes/auth.js` (`/login`, `/google`)
- Test: `backend/test/api.test.js`

**Interfaces:**
- Produces: `User.role: 'user'|'admin'` (default `'user'`), `User.status: 'active'|'suspended'` (default `'active'`), both kept in `toJSON`. `authRequired` sets `req.userId` and `req.user` (the loaded doc).

- [ ] **Step 1: Write failing tests** in `api.test.js`. In `before`, stub `User.findById` (no Mongo) to return `{ _id, role: 'user', status: 'active' }` for the existing test id so existing tests keep passing; let each new test override it. Add:
  - `test('a suspended user is rejected on authed routes')` — stub returns `status: 'suspended'`; `POST /api/feedback` → 403, body `{ error: 'Account suspended' }`.
  - `test('a token for a deleted user is rejected')` — stub returns `null` → 401.
  - `test('login refuses a suspended account')` — stub `User.findOne` to a suspended user whose `verifyPassword` resolves `true` → 403 `'Account suspended'`.
- [ ] **Step 2: Run** `cd backend && npm test` — the new tests FAIL.
- [ ] **Step 3: Implement.** Add the two enum fields. Make `authRequired` async: verify the JWT, `User.findById(payload.sub)`; missing → 401 `'Invalid or expired token'`; suspended → 403 `'Account suspended'`. In `/login` and `/google`, return 403 `'Account suspended'` before `signToken` when the user is suspended.
- [ ] **Step 4: Run** `npm test` — all PASS.
- [ ] **Step 5: Commit** `git commit -m "Add user roles and account suspension"`

### Task 2: Admin gate, audit log and router skeleton

**Files:**
- Create: `backend/models/AuditLog.js`, `backend/routes/admin.js`, `backend/test/admin.test.js`
- Modify: `backend/middleware/auth.js`, `backend/server.js`

**Interfaces:**
- Consumes: Task 1 `authRequired`, `req.user`.
- Produces: `adminRequired(req, res, next)` exported from `middleware/auth.js`. `audit(req, action, targetType, targetId, summary): void` in `routes/admin.js` (fire-and-forget, never throws). `AuditLog` fields: `adminId` (ObjectId ref User), `action`, `targetType`, `targetId` (strings), `summary` (≤ 300 chars), timestamps, index `{ createdAt: -1 }`. Router mounted at `/api/admin` behind `adminRequired`.

- [ ] **Step 1: Write failing tests** in `admin.test.js` (same harness as `api.test.js`: stub models, `app.listen(0)`):
  - `test('admin routes reject a missing token')` → `GET /api/admin/system` 401.
  - `test('admin routes reject a non-admin user')` → stub `role: 'user'` → 403 `{ error: 'Admin only' }`.
  - `test('admin routes reject a suspended admin')` → 403.
- [ ] **Step 2: Run** `npm test` — FAIL (404).
- [ ] **Step 3: Implement** `adminRequired`: run `authRequired`, then require `req.user.role === 'admin'`, else 403 `'Admin only'`. Create the router with a placeholder `GET /system` (filled in Task 6) and mount it in `server.js` before the 404 handler.
- [ ] **Step 4: Run** `npm test` — PASS.
- [ ] **Step 5: Commit** `git commit -m "Add the admin gate and audit log"`

### Task 3: API usage logging, backfill and makeAdmin scripts

**Files:**
- Create: `backend/models/ApiUsage.js`, `backend/utils/admin.js`, `backend/scripts/backfillUsage.js`, `backend/scripts/makeAdmin.js`
- Modify: `backend/routes/ai.js`
- Test: `backend/test/api.test.js`

**Interfaces:**
- Produces: `ApiUsage` fields `kind` (`vlm|llm|image|ikea`), `userId`, `ok` (bool), `status` (number), `ms` (number), `cached` (bool, default false), `inputTokens`, `outputTokens`, `backfilled` (bool, default false), `designId` (ObjectId, sparse), timestamps, index `{ createdAt: -1 }`. `logUsage(fields): void` in `routes/ai.js` — `ApiUsage.create(fields).catch(console.error)`, never awaited. `parseImageId(url): string|null` in `utils/admin.js` — returns the 24-hex id from a URL ending `/api/images/<id>`, else `null`.

- [ ] **Step 1: Write failing tests:**
  - `test('ikea cache hits are logged as cached usage')` — capture `ApiUsage.create` calls; after a cache-hit request there is one row `{ kind: 'ikea', ok: true, cached: true }`.
  - `test('a failing usage write does not break the AI route')` — `ApiUsage.create` rejects; the `/api/ai/ikea` cache hit still returns 200 with its products.
  - `test('parseImageId reads stored image urls only')` — `https://api.forgeroom.naabel.com/api/images/64b0000000000000000000aa` → `'64b0000000000000000000aa'`; `https://example.com/x.png` → `null`; `null` → `null`.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** `logUsage` calls in `/vlm` and `/llm` (inside `askClaude`; tokens from `msg.usage.input_tokens` / `output_tokens`), `/image`, and `/ikea` (cache hit → `cached: true`; upstream → `cached: false`), with `ms` measured around the upstream call and `ok` = 2xx status.
- [ ] **Step 4: Write `scripts/makeAdmin.js <email>`** — calls `dns.setServers(['8.8.8.8'])`, connects with `MONGODB_URI`, sets `role: 'admin'`, prints the user, and exits non-zero if not found.
- [ ] **Step 5: Write `scripts/backfillUsage.js`** per the spec's "Usage backfill": for each `Design` with no existing `ApiUsage` row for its `designId`, insert `vlm` + `llm` rows at `design.createdAt`, plus an `image` row when `parseImageId(generatedImageUrl)` names a stored `Image`. All rows `backfilled: true, ok: true`. Prints inserted counts; a second run inserts 0.
- [ ] **Step 6: Run** `npm test` — PASS.
- [ ] **Step 7: Commit** `git commit -m "Log AI and IKEA usage and add admin scripts"`

### Task 4: Users admin routes

**Files:**
- Modify: `backend/routes/admin.js`, `backend/utils/admin.js`
- Test: `backend/test/admin.test.js`

**Interfaces:**
- Consumes: `audit`, `adminRequired`.
- Produces: `pageParams(query) -> { page, limit, skip }` in `utils/admin.js` (page ≥ 1; limit 1–100, default 20). Routes: `GET /users?q=&provider=email|google&status=&role=&page=&limit=` (items include `designCount`); `GET /users/:id` → `{ user, designs, feedback }`; `PATCH /users/:id` body `{ status?, role? }`; `DELETE /users/:id`.

- [ ] **Step 1: Write failing tests:**
  - `test('pageParams clamps page and limit')` — `pageParams({ page: '-3', limit: '9999' })` → `{ page: 1, limit: 100, skip: 0 }`; `pageParams({})` → `{ page: 1, limit: 20, skip: 0 }`.
  - `test('an admin cannot change their own account')` — `PATCH /users/<own id> { status: 'suspended' }` → 400 `'You cannot change your own account'`.
  - `test('the last active admin cannot be demoted')` — stub `User.countDocuments` → 1; demoting another admin → 400 `'At least one active admin is required'`.
  - `test('a malformed user id returns 404')`.
  - `test('PATCH rejects unknown status values')` → 400.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** the routes. `q` is a case-insensitive, regex-escaped match on `name` and `email`. The delete cascade follows the spec's "Cascades": `Design`, `Image` (by `userId`), `Feedback`, `Otp` (by email), then the user. Audit actions: `user.suspend`, `user.reactivate`, `user.promote`, `user.demote`, `user.delete`.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `git commit -m "Add admin user management routes"`

### Task 5: Designs, announcements and feedback admin routes

**Files:**
- Modify: `backend/routes/admin.js`, `backend/models/Feedback.js` (add `reviewedAt: { type: Date, default: null }`)
- Test: `backend/test/admin.test.js`

**Interfaces:**
- Consumes: `parseImageId`, `pageParams`, `audit`.
- Produces: `GET /designs?style=&roomType=&from=&to=` (ISO dates), `GET /designs/:id`, `DELETE /designs/:id`; `GET|POST /announcements`, `PATCH|DELETE /announcements/:id` (`type` ∈ `recommendation|app_update`, `title` 1–120 chars, `body` 1–1000, `active` bool); `GET /feedback?rating=&reviewed=`, `PATCH /feedback/:id { reviewed: true }` sets `reviewedAt`.

- [ ] **Step 1: Write failing tests:**
  - `test('announcement create validates type and title')` — bad type → 400; a valid body → 201 and one audit row captured.
  - `test('deleting a design removes its stored images')` — the stubbed `Image.deleteMany` receives both ids parsed from `generatedImageUrl` and `roomPhotoUrl`.
  - `test('reviewing feedback sets reviewedAt')`.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** the routes. Audit actions: `design.delete`, `announcement.create`, `announcement.update`, `announcement.delete`, `feedback.review`.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `git commit -m "Add admin routes for designs, announcements and feedback"`

### Task 6: Stats, usage, system, audit and CSV export

**Files:**
- Modify: `backend/routes/admin.js`, `backend/utils/admin.js`
- Test: `backend/test/admin-utils.test.js`, `backend/test/admin.test.js`

**Interfaces:**
- Produces in `utils/admin.js`:
  - `COST = { vlm: 0.0175, llm: 0.0175, image: 0.045, ikea: 0 }`, `IKEA_MONTHLY_QUOTA = 250`, `ANTHROPIC_KEY_EXPIRES = '2027-01-31'`.
  - `estimateCost(counts: { vlm, llm, image, ikea }) -> number` (USD, rounded to 2 dp).
  - `toCsv(rows: object[], columns: string[]) -> string` — header row, CRLF line ends, RFC 4180 quoting, and a `'` prefix on cells starting with `= + - @`.
  - `buildAttention({ lowFeedback, failedRenders24h, ikeaUsed, now }) -> Array<{ level: 'critical'|'warning'|'info', kind: 'feedback'|'system', title, body, meta, action, targetId? }>`. Rules: ≥ 3 failed renders in 24 h → critical; each unreviewed feedback ≤ 2★ → warning; IKEA used ≥ 80% of quota → warning; key expiry ≤ 60 days → info, ≤ 14 days → warning, already past → critical "expired".
- Routes: `GET /stats?days=7|30|90` → `{ kpis, series: { designs: [{ date, rendered, textOnly }], users: [{ date, count }] }, ratings, topStyles, topRoomTypes, latestDesigns, attention, budget }`; `GET /usage?month=YYYY-MM` → `{ byKind, okRate, avgMs, cost, ikea: { used, cached, quota }, recent, backfilledCount }` (`okRate` and `avgMs` exclude backfilled rows); `GET /system` → `{ db, uptimeSec, version, keys: { anthropic, openai, rapid, resend, google }, keyExpires, counts }`; `GET /audit?adminId=&action=`; `GET /export/:kind` for `users|designs|feedback` (`Content-Type: text/csv`, `Content-Disposition: attachment; filename="<kind>-YYYY-MM-DD.csv"`).

- [ ] **Step 1: Write failing tests** in `admin-utils.test.js`:
  - `estimateCost({ vlm: 10, llm: 10, image: 4, ikea: 50 })` → `0.53`.
  - `toCsv([{ name: 'Tan, Daniel' }, { name: '=HYPERLINK(1)' }], ['name'])` → `'name\r\n"Tan, Daniel"\r\n\'=HYPERLINK(1)'`.
  - `buildAttention({ lowFeedback: [], failedRenders24h: 4, ikeaUsed: 221, now: new Date('2026-11-29') })` → contains a `critical` system item, a `warning` IKEA item, and an `info` key-expiry item whose body mentions `63 days`.
  - In `admin.test.js`, `test('/system never returns key values')` — with `process.env.OPENAI_API_KEY = 'sk-secret'`, the response text does not contain `sk-secret` and `keys.openai === true`.
  - `test('export rejects unknown kinds')` → 404.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** the helpers and routes; group series with `$dateToString` in `Asia/Kuala_Lumpur`.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `git commit -m "Add admin stats, usage, system, audit and export routes"`

### Task 7: Admin app foundation — entry, API client, session, shell, sign-in

**Files:**
- Create: `lib/admin_main.dart`, `lib/admin/admin_api.dart`, `lib/admin/admin_session.dart`, `lib/admin/widgets/admin_shell.dart`, `lib/admin/widgets/brand_mark.dart`, `lib/admin/widgets/press_scale.dart`, `lib/admin/screens/sign_in_screen.dart`, `assets/admin/forge_mark.svg`
- Modify: `pubspec.yaml` (add `flutter_svg: ^2.0.10`; add asset folder `assets/admin/`)
- Test: `test/admin/admin_shell_test.dart`

**Interfaces:**
- Produces:
  - `class AdminApi { AdminApi(AdminSession session, {http.Client? client}); Future<Map<String, dynamic>> get(String path, [Map<String, String>? query]); Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body); Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body); Future<void> delete(String path); Future<String> getText(String path); }` — base `AppConstants.apiBaseUrl`; throws `AdminApiException(int status, String message)`; on 401/403 it calls `session.signOut()`.
  - `class AdminSession extends ChangeNotifier { AppUser? user; String? token; bool get signedIn; Future<void> load(); Future<void> signIn(String email, String password); Future<void> signOut(); }` — `signIn` POSTs `/api/auth/login`; if `json['user']['role'] != 'admin'` it throws `AdminApiException(403, "This account isn't an admin.")` and stores nothing.
  - `enum AdminSection { overview, usage, system, users, designs, announcements, feedback, activity, admins }`.
  - `AdminShell({required AdminSection section, required ValueChanged<AdminSection> onSelect, required Widget child, Map<AdminSection, String> badges = const {}})` — the sidebar per Global Constraints; becomes a `Drawer` below 900 px.
  - `AdminPageHeader({required String eyebrow, required String title, List<Widget> actions = const []})` in `admin_shell.dart`.
  - `BrandMark()` (SVG tile + wordmark), `PressScale({required Widget child})` (0.97 / 160 ms).
- `forge_mark.svg` is the mark from the R1 artboard (strokes `#FFF8F0`, lamp fill `#F2D9A6`, leaves `#9DBF8F`, 24×24 viewBox). Copy it to `web/favicon.svg` for the admin build only (Task 11).

- [ ] **Step 1: Write failing widget tests:**
  - `testWidgets('sign-in rejects a non-admin account')` — a fake `http.Client` returns 200 `{ token, user: { role: 'user' } }`; after submit the text `This account isn't an admin.` is shown, and `SharedPreferences` has no `forge_admin_token`.
  - `testWidgets('shell shows the three nav groups and the brand')` — finds `MONITOR`, `MANAGE`, `SECURITY`, `ADMIN CONSOLE`.
- [ ] **Step 2: Run** `flutter test test/admin/` — FAIL.
- [ ] **Step 3: Implement.** `admin_main.dart` loads `.env` like `main.dart` does and builds `MaterialApp(title: 'ForgeRoom Admin')` with the app theme, showing `SignInScreen` or the shell based on `AdminSession`. Screens for Tasks 8–10 start as placeholders.
- [ ] **Step 4: Run** `flutter test test/admin/` and `flutter analyze` — PASS, no issues.
- [ ] **Step 5: Commit** `git commit -m "Add the admin app shell and sign-in"`

### Task 8: Overview screen

**Files:**
- Create: `lib/admin/screens/overview_screen.dart`, `lib/admin/widgets/kpi_strip.dart`, `lib/admin/widgets/sparkline.dart`, `lib/admin/widgets/bar_chart.dart`, `lib/admin/widgets/palette_strip.dart`, `lib/admin/widgets/attention_list.dart`, `lib/admin/widgets/state_chip.dart`
- Test: `test/admin/overview_screen_test.dart`

**Interfaces:**
- Consumes: `AdminApi.get('/api/admin/stats', {'days': '30'})` shape from Task 6.
- Produces (reused by Tasks 9–10): `PaletteStrip(List<Color> colors, {double width = 90, double height = 18})`; `StateChip(String label, ChipTone tone)` with `enum ChipTone { ok, warning, critical, neutral }`; `Sparkline(List<num> values, {required Color color})` (CustomPainter); `StackedBarChart(List<(int rendered, int textOnly)> days)`.

- [ ] **Step 1: Write failing tests** with a fake `AdminApi` returning a fixture:
  - `testWidgets('overview shows KPIs, the alert banner and attention items')` — finds `128`, `IKEA search quota at 88%`, `Room renders failing`.
  - `testWidgets('attention tabs filter by kind')` — tapping `Feedback` hides the system items.
  - `testWidgets('overview shows an error state with retry')` — the API throws; `Retry` refetches.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** the R1 layout with R2's attention section: header (date eyebrow, title "Overview", 7/30/90 segmented control, "New announcement" pill that switches to Announcements), alert banner (first warning or critical system item), KPI strip with sparklines, designs-per-day stacked bars plus ratings, the Needs attention list (tabs All / Feedback / System; Dismiss → `PATCH /api/admin/feedback/:id { reviewed: true }`), the latest designs table with palette strips, and the API budget card.
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `git commit -m "Add the admin overview screen"`

### Task 9: Manage screens — Users, Designs, Announcements, Feedback

**Files:**
- Create: `lib/admin/widgets/table_detail_layout.dart`, `lib/admin/widgets/admin_table.dart`, `lib/admin/widgets/confirm_dialog.dart`, `lib/admin/screens/users_screen.dart`, `lib/admin/screens/designs_screen.dart`, `lib/admin/screens/announcements_screen.dart`, `lib/admin/screens/feedback_screen.dart`
- Test: `test/admin/users_screen_test.dart`, `test/admin/announcements_screen_test.dart`

**Interfaces:**
- Consumes: Task 4–5 routes; `PaletteStrip`, `StateChip`, `AdminPageHeader`.
- Produces: `TableDetailLayout({required Widget table, Widget? detail})` (8/12 + 4/12 columns; stacks below 1100 px); `AdminTable<T>({required columns, required rows, sortKey, sortAscending, onSort, onSelect, selected, required int page, required int total, onPage})` with sortable headers, tabular figures, hover tint, and the selected row in clay tint with a 3 px clay left edge; `Future<bool> confirmDestructive(BuildContext context, {required String title, required String body, required String confirmLabel})`.

- [ ] **Step 1: Write failing tests:**
  - `testWidgets('suspending a user asks for confirmation then patches')` — tap a row, tap `Suspend account`, confirm → the fake API received `PATCH /api/admin/users/<id> { status: 'suspended' }`, and the badge shows `Suspended`.
  - `testWidgets('cancelling delete sends nothing')`.
  - `testWidgets('announcement form blocks an empty title')`.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** each screen on `TableDetailLayout` per R3: search (300 ms debounce) + filters, table, and a detail panel with actions. Users: Suspend/Reactivate, Promote/Demote, Delete. Designs: render, room photo, analysis, palette, furniture; Delete. Announcements: list, plus a create/edit form in the detail panel, active toggle, delete. Feedback: star filter, reviewed toggle, distribution header. Export CSV buttons call `getText('/api/admin/export/<kind>')` and trigger a browser download (mechanism is the builder's choice).
- [ ] **Step 4: Run** — PASS.
- [ ] **Step 5: Commit** `git commit -m "Add admin manage screens"`

### Task 10: API usage, System status, Activity log, Admins

**Files:**
- Create: `lib/admin/screens/usage_screen.dart`, `lib/admin/screens/system_screen.dart`, `lib/admin/screens/activity_screen.dart`, `lib/admin/screens/admins_screen.dart`
- Test: `test/admin/system_screen_test.dart`

**Interfaces:**
- Consumes: `/usage`, `/system`, `/audit`, `/users?role=admin`, `PATCH /users/:id { role }`; `AdminTable`, `StateChip`, `confirmDestructive`.

- [ ] **Step 1: Write failing test:** `testWidgets('system screen shows key status and expiry countdown')` — fixture `keys.openai = false`, `keyExpires = '2027-01-31'`, screen built with an injected `now` of 2026-11-29 → finds `Not configured` and `63 days`.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement.**
  - **Usage:** month picker, per-kind counts, ok rate, average latency, estimated cost, IKEA used/cached vs 250, recent calls table, and the caption "Estimated from per-call costs. Earlier rows are backfilled estimates."
  - **System:** DB state, uptime, version, key rows (Configured / Not configured chips), expiry banner, collection counts.
  - **Activity:** filterable audit table.
  - **Admins:** list, a "Promote by email" form, and Demote with confirmation.
- [ ] **Step 4: Run** `flutter test test/admin/` and `flutter analyze` — PASS.
- [ ] **Step 5: Commit** `git commit -m "Add admin usage, system, activity and admins screens"`

### Task 11: Deploy and seed

**Files:** none new (operations).

- [ ] **Step 1:** `cd backend && npm test` and `flutter test` — all PASS.
- [ ] **Step 2:** Deploy the backend with `railway up --service backend --ci` from `backend/` in PowerShell under the `C:\Users\...` path (see the deployment notes in memory). Verify `GET https://api.forgeroom.naabel.com/api/admin/system` without a token → 401.
- [ ] **Step 3:** Run `node scripts/makeAdmin.js <the user's own account email>`, then `node scripts/backfillUsage.js` twice against production; the second run reports 0 inserted.
- [ ] **Step 4:** Build with `flutter build web --release -t lib/admin_main.dart --dart-define=API_BASE_URL=https://api.forgeroom.naabel.com --output build/admin_deploy`; copy `assets/admin/forge_mark.svg` to `build/admin_deploy/favicon.svg`; check `Caddyfile`, `assets/.env` and `AssetManifest` are in the output.
- [ ] **Step 5:** Create the Railway service `admin` in project `forgeroom`, run `railway up ..\build\admin_deploy --path-as-root --no-gitignore --service admin --ci`, and add the custom domain `admin.forgeroom.naabel.com` with its DNS record in Railway.
- [ ] **Step 6:** Smoke test in a browser: sign in as admin, open every sidebar page, suspend and reactivate a throwaway test user, create and delete an announcement, export each CSV. Delete the test user afterwards.
- [ ] **Step 7:** Confirm the mobile PWA still logs in and generates a design.
