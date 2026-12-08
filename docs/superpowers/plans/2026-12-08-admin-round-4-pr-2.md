# Admin round 4, PR 2: App activity console Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show the app activity that PR 1 records. The admin console gets a new **App activity** page (daily active chart, 5 tiles, filterable feed, CSV), and Users gets last-active and recent-activity detail.

**Architecture:** The backend gets three admin API changes in `backend/routes/admin.js`: a summary route, a feed route, and extra fields on `GET /users/:id`. It also gets a new CSV kind and two pure helpers in `backend/utils/admin.js`. The console gets one new screen, `lib/admin/screens/app_activity_screen.dart`, which also holds the event wording the Users panel reuses. `AdminHome` connects the two pages: you can go from Users to App activity filtered to one user, and from a feed row back to that user in Users.

**Tech Stack:** Node/Express/Mongoose, `node --test` + `node:assert`; Flutter web (admin entry `lib/admin_main.dart`), `flutter_test`, `http/testing.dart` `MockClient`.

**Spec:** [docs/superpowers/specs/2026-12-08-admin-round-4-app-activity-design.md](../specs/2026-12-08-admin-round-4-app-activity-design.md). The sections this plan covers are "Backend → 5. Admin API" and "Admin console". PR 1 (recording) is merged and live as #184.

## Global Constraints

- New branch `admin-round-4-pr2` from `main` (2e0d8a7). No new packages, backend or Flutter.
- Every admin route lives in `backend/routes/admin.js`, which is already behind `adminRequired`. Wrap handlers in `wrap()`, and page lists with the existing `list()` helper (`{ items, total, page, limit }`, 20 per page by default, 100 max).
- "Day" means a Malaysian calendar day. Use `klDates`, `klMidnight` and `TZ` from `utils/admin.js`, and the route file's existing `klDay` `$dateToString` expression.
- **`active` events are never shown** in the feed, the user panel or the CSV. They only drive `dailyActive`.
- `dailyActive` counts **distinct `userId`** per day, never rows, even though PR 1 writes one `active` row per user per day.
- CSV cells go through the existing `toCsv`/`csvCell`. It already puts `'` in front of `= + - @`, tab and CR. Don't build CSV by hand.
- Feed group → types, exactly:
  - `feature` → `pdf_download`, `share_image`, `share_pdf`, `share_text`, `ikea_tap`, `paywall_open`, `design_saved`
  - `error` → `app_error`
  - `security` → `login_failed`, `password_reset_request`
  - `deleted` → `account_deleted`
  - none or unknown → every type except `active`
- Feed `days` is 1, 7, 30 or 90; anything else means **7**. Feed `platform` is `web`, `android`, `ios` or `unknown`; anything else is ignored.
- Console copy:
  - Kind tags read **"Feature", "Error", "Security", "Account"**. `account_deleted` is "Account".
  - The menu item reads **"App activity"**, in MONITOR, right after Overview.
  - "Quiet" means `lastActiveAt` is 14 or more days old.
  - The user cell reads **"(no account)"** when there is no user, and **"Deleted user"** for `account_deleted`.
- Kind tag tones (StateChip; they differ in lightness as well as hue): Feature `ChipTone.ok`, Error `ChipTone.critical`, Security `ChipTone.warning`, Account `ChipTone.neutral`.
- Mockups and tests use invented names only, never production users.
- Backend tests never touch Mongo. Inside each test, stub `AppEvent.find`, `AppEvent.countDocuments`, `AppEvent.aggregate`, `User.aggregate` and `User.countDocuments`, and restore them in `finally`. This is the pattern already used in `backend/test/admin.test.js`.
- No AI tokens in any check.

## Review Focus

1. **A user with no `lastActiveAt`** (signed up before PR 1, or hasn't opened the app since). The Users table shows "—" with no "quiet" mark, and the panel says "Not recorded yet". The summary counts don't break. Tests in Task 1 (summary) and Task 4 (`isQuiet(null)`, panel text).
2. **The daily chart on a day with no events, or on a brand-new database.** `dailyActive` always has 30 entries, oldest first, ending today (Malaysian time), with `n: 0` filled in. The chart draws an empty but stable 30-bar row. Tests in Task 1 and Task 3.
3. **An event label that starts with `=`, `+`, `-` or `@`.** IKEA product names and error messages come from users, so the CSV must defuse them. Test in Task 2.
4. **A feed row with no user** (anonymous `app_error`, `login_failed` for an unknown email, `account_deleted`). Tapping it does nothing, and the user cell shows the right fallback text. Test in Task 3.
5. **`group=__proto__` or `group=constructor` on the feed.** It is treated as "all": never a 500, never a prototype lookup (`Object.hasOwn`). Test in Task 2.

---

### Task 1: Summary API

**Files:**
- Modify: `backend/utils/admin.js`. Add 2 helpers and export them.
- Modify: `backend/routes/admin.js`. Require `AppEvent`, and add the route in a new `// ---- App activity ----` section after Generations.
- Test: `backend/test/admin-utils.test.js`, `backend/test/admin.test.js`

**Interfaces:**
- Produces: `fillDays(dates: string[], rows: {_id: string, n: number}[]) -> {day, n}[]`. One entry per date, in date order, with 0 when a date has no row.
- Produces: `compareVersions(a: string, b: string) -> number`. It compares numeric parts split on `.` and `+`, so `'1.0.10+2' > '1.0.9+5'` and `'1.1.0' > '1.0.0+9'`. A missing part counts as 0. Sort newest first with `(a, b) => compareVersions(b, a)`.
- Produces: `GET /api/admin/app-activity/summary` returns
  ```
  { activeToday, active7, active30, totalUsers,
    dailyActive: [{ day: 'YYYY-MM-DD', n }] × 30,
    platforms: { web, android, ios, unknown },
    versions: [{ version, n }],
    features: { ikea_tap, pdf_download, share, paywall_open },
    errors: { count, users },
    security: { login_failed, password_reset_request, account_deleted } }
  ```
- Query shapes. The tests dispatch stubs on them, so keep these exact shapes:
  - **Counts:** `User.countDocuments({ lastActiveAt: { $gte: klMidnight(today) } })`, then the same with `now − 7 d` and with `now − 30 d`, then `User.countDocuments({})` for `totalUsers`.
  - **Daily active:** `AppEvent.aggregate`, whose first stage is `{ $match: { type: 'active', createdAt: { $gte: klMidnight(dates[0]) } } }`. Then `{ $group: { _id: { day: klDay, userId: '$userId' } } }`, then `{ $group: { _id: '$_id.day', n: { $sum: 1 } } }`.
  - **7-day counts:** `AppEvent.aggregate`, whose first stage is `{ $match: { createdAt: { $gte: now − 7 d }, type: { $in: [...] } } }`. Group by `$type` with `n` and `users: { $addToSet: '$userId' }`.
    - `errors.users` is the number of non-null ids in the `app_error` row.
    - `share` is the sum of the three share types.
  - **Platforms and versions:** `User.aggregate`, whose first stage is `{ $match: { lastActiveAt: { $gte: now − 30 d } } }`. Group by `{ p: '$lastPlatform', v: '$lastAppVersion' }` with `n`.
    - `platforms` sums `n` by `p`. An empty or unknown `p` counts as `unknown`.
    - `versions` keeps `p === 'android'` with a non-empty `v`, sums by `v`, and sorts newest first.

- [ ] **Step 1: Write the failing helper tests** in `admin-utils.test.js`

```js
test('fillDays fills missing days with 0, in date order', () => {
  assert.deepEqual(
    fillDays(['2026-12-06', '2026-12-07', '2026-12-08'], [{ _id: '2026-12-08', n: 2 }, { _id: '2026-11-01', n: 9 }]),
    [{ day: '2026-12-06', n: 0 }, { day: '2026-12-07', n: 0 }, { day: '2026-12-08', n: 2 }],
  );
  assert.equal(fillDays(['2026-12-08'], []).length, 1);
});

test('compareVersions orders by numeric parts, build number last', () => {
  const sorted = ['1.0.9+5', '1.0.10+2', '1.0.0+9', '1.1.0', '1.0.10+3'].sort((a, b) => compareVersions(b, a));
  assert.deepEqual(sorted, ['1.1.0', '1.0.10+3', '1.0.10+2', '1.0.9+5', '1.0.0+9']);
  assert.equal(compareVersions('1.0', '1.0.0'), 0);
});
```

- [ ] **Step 2: Write the failing route test** in `admin.test.js`: `'app activity summary: counts, 30 filled days of distinct users, platforms, android versions, 7-day groups'`.
  - Stub `User.countDocuments` to return 3, 5, 8 and 20, chosen by the `lastActiveAt.$gte` it gets. The newest cutoff gives 3, and `{}` gives 20.
  - Stub `AppEvent.aggregate`.
    - When `p[0].$match.type === 'active'`, capture the pipeline and return `[{ _id: <today's klDates(1)[0]>, n: 2 }]`.
    - Otherwise return `[{ _id: 'ikea_tap', n: 4, users: [] }, { _id: 'share_text', n: 1, users: [] }, { _id: 'share_pdf', n: 2, users: [] }, { _id: 'app_error', n: 3, users: [OTHER_ID, null, OTHER_ID2] }, { _id: 'login_failed', n: 2, users: [] }]`.
  - Stub `User.aggregate` to return `[{ _id: { p: 'web', v: '1.0.0+1' }, n: 5 }, { _id: { p: 'android', v: '1.0.0+1' }, n: 2 }, { _id: { p: 'android', v: '1.0.1+2' }, n: 1 }, { _id: { p: '', v: '' }, n: 1 }]`.
  - Assert:

```js
assert.deepEqual([b.activeToday, b.active7, b.active30, b.totalUsers], [3, 5, 8, 20]);
assert.equal(b.dailyActive.length, 30);
assert.deepEqual(b.dailyActive.at(-1), { day: today, n: 2 });
assert.equal(b.dailyActive[0].n, 0);
assert.deepEqual(Object.keys(dailyPipeline[1].$group._id).sort(), ['day', 'userId']); // distinct users
assert.deepEqual(b.platforms, { web: 5, android: 3, ios: 0, unknown: 1 });
assert.deepEqual(b.versions, [{ version: '1.0.1+2', n: 1 }, { version: '1.0.0+1', n: 2 }]);
assert.deepEqual(b.features, { ikea_tap: 4, pdf_download: 0, share: 3, paywall_open: 0 });
assert.deepEqual(b.errors, { count: 3, users: 2 });
assert.deepEqual(b.security, { login_failed: 2, password_reset_request: 0, account_deleted: 0 });
```

  `OTHER_ID2 = '64b0000000000000000000c3'`.

- [ ] **Step 3: Run them and see them fail**

Run: `cd backend && node --test test/admin-utils.test.js test/admin.test.js`
Expected: FAIL. `fillDays is not a function`, and the summary route returns 404.

- [ ] **Step 4: Implement** `fillDays` and `compareVersions` in `utils/admin.js`, and the summary route in `routes/admin.js`, using the query shapes above. Run the 4 counts and 3 aggregates in one `Promise.all`.

- [ ] **Step 5: Run the tests again**

Run: `cd backend && npm test`
Expected: all pass (145 + 3).

- [ ] **Step 6: Commit**

```bash
git add backend/utils/admin.js backend/routes/admin.js backend/test/admin-utils.test.js backend/test/admin.test.js
git commit -m "Admin: app activity summary API"
```

### Task 2: Feed, user detail and CSV APIs

**Files:**
- Modify: `backend/routes/admin.js`. Add the feed route in the App activity section, change `GET /users/:id`, and add to `EXPORTS`.
- Test: `backend/test/admin.test.js`

**Interfaces:**
- Consumes: `AppEvent` (required in Task 1), `list()`, `OWNER`, `isObjectId`.
- Produces: `GET /api/admin/app-activity?group=&platform=&days=&userId=&page=&limit=` returns `{ items, total, page, limit }`.
  - Each item is an `AppEvent`, with `userId` populated as `{ _id, name, email }` or null.
  - The filter is `{ type, createdAt: { $gte: now − days }, platform?, userId? }`, newest first.
  - The group map, as written in Global Constraints, is a `const FEED_GROUPS` in the route file.
- Produces: `GET /api/admin/users/:id` gains two fields:
  - `recentActivity`: up to 10 events, from `AppEvent.find({ userId: id, type: { $ne: 'active' } })`, sorted `{ createdAt: -1 }`, then `.limit(10).lean()`.
  - `failedLogins30d`: `AppEvent.countDocuments({ userId: id, type: 'login_failed', createdAt: { $gte: now − 30 d } })`.
- Produces: export kind `app-events`, with columns `['when', 'kind', 'type', 'user', 'email', 'platform', 'appVersion', 'label']`.
  - Rows: every event except `active`, newest first, with `OWNER` populated.
  - `kind` is Feature / Error / Security / Account, taken from `FEED_GROUPS`.
  - `user` is `who(e.userId).name`, or `''`.
- The users list needs no change. Its rows already carry `lastActiveAt`, `lastPlatform` and `lastAppVersion`, because `PUBLIC_USER` only drops the hash. Step 1 pins this.

- [ ] **Step 1: Write the failing tests** in `admin.test.js`.

**Test 1: `'app activity feed: groups, days, platform and user filters; never active'`.** Capture the filter passed to `AppEvent.find`, with a `sort/skip/limit/populate/lean` chain like the generations test.

```js
await call('GET', '/api/admin/app-activity');
assert.deepEqual(filter.type, { $ne: 'active' });
assert.ok(Math.abs(Date.now() - 7 * 864e5 - filter.createdAt.$gte) < 5000);
await call('GET', '/api/admin/app-activity?group=error&days=30&platform=android&userId=' + OTHER_ID);
assert.deepEqual(filter.type, { $in: ['app_error'] });
assert.ok(Math.abs(Date.now() - 30 * 864e5 - filter.createdAt.$gte) < 5000);
assert.equal(filter.platform, 'android');
assert.equal(String(filter.userId), OTHER_ID);
await call('GET', '/api/admin/app-activity?group=__proto__&days=5&platform=mac&userId=nope');
assert.deepEqual(filter.type, { $ne: 'active' });
assert.ok(Math.abs(Date.now() - 7 * 864e5 - filter.createdAt.$gte) < 5000);
assert.equal(filter.platform, undefined);
assert.equal(filter.userId, undefined);
await call('GET', '/api/admin/app-activity?group=feature');
assert.deepEqual(filter.type.$in, ['pdf_download', 'share_image', 'share_pdf', 'share_text', 'ikea_tap', 'paywall_open', 'design_saved']);
```

**Test 2: `'user detail adds recent activity without active, and wrong passwords in 30 days'`.**
- Put a user `OTHER_ID` in `users`.
- Stub whatever the route calls: `User.findById(...).select().lean()`, `Design.find`, `Feedback.find` and `Payment.find` as empty chains, and the dependencies of `getBilling`.
- Capture the `AppEvent.find` filter and its `.limit()` argument, and the `AppEvent.countDocuments` filter. The count stub returns 2.
- Assert:
  - `body.recentActivity` is the stubbed rows, and `body.failedLogins30d === 2`.
  - The find filter is `{ userId: OTHER_ID, type: { $ne: 'active' } }`, and the limit is 10.
  - The count filter's `type` is `'login_failed'`, and its `createdAt.$gte` is about 30 days ago.

**Test 3: `'app-events export: columns, kind labels, deleted user, formula labels defused'`.** Stub `AppEvent.find` with two rows:
- `{ type: 'ikea_tap', label: '=HYPERLINK("x")', userId: { name: 'Aina', email: 'a@x.co' }, platform: 'web', appVersion: '1.0.0+1', createdAt: d }`
- `{ type: 'account_deleted', label: '', userId: null, platform: 'unknown', appVersion: '', createdAt: d }`

```js
const lines = await csvLines('app-events');
assert.equal(lines[0], 'when,kind,type,user,email,platform,appVersion,label');
assert.match(lines[1], /,Feature,ikea_tap,Aina,a@x\.co,web,1\.0\.0\+1,"'=HYPERLINK\(""x""\)"$/);
assert.match(lines[2], /,Account,account_deleted,,,unknown,,$/);
```

Also assert that the export's find filter is `{ type: { $ne: 'active' } }`.

**Test 4: `'users list rows carry last active fields'`.** Use the same stub as `'users list items carry proUntil'`, with `lastActiveAt`, `lastPlatform: 'android'` and `lastAppVersion: '1.0.0+1'` on the row. Assert that all three come back. This test passes at once: it pins existing behaviour, so it has no red step.

- [ ] **Step 2: Run them and see the new routes fail**

Run: `cd backend && node --test test/admin.test.js`
Expected: the feed and export tests FAIL with 404. The detail test fails with `recentActivity` undefined.

- [ ] **Step 3: Implement** `FEED_GROUPS`, the feed route, the two extra `Promise.all` entries on `GET /users/:id` (returned as `recentActivity` and `failedLogins30d`), and `EXPORTS['app-events']`. Update the `GET /export/:kind` comment to list the new kind.

- [ ] **Step 4: Run all backend tests**

Run: `cd backend && npm test`
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add backend/routes/admin.js backend/test/admin.test.js
git commit -m "Admin: app activity feed, user activity detail, app-events CSV"
```

### Task 3: App activity page

**Files:**
- Create: `lib/admin/screens/app_activity_screen.dart`
- Modify: `lib/admin/widgets/charts.dart`. Add a `tooltips` parameter to `StackedBarChart`.
- Modify: `lib/admin/widgets/admin_shell.dart`. Add `AdminSection.appActivity` with label "App activity" and icon `Icons.insights_outlined`, in the MONITOR group after `overview`.
- Modify: `lib/admin_main.dart`, for the `AdminHome` wiring.
- Test: `test/admin/app_activity_screen_test.dart` (new), `test/admin/admin_shell_test.dart`

**Interfaces:**
- Consumes: the summary and feed routes from Tasks 1–2; their response shapes are in those tasks' Interfaces blocks.
- Consumes these existing widgets and helpers: `PagedList`, `AdminTable`, `AdminColumn`, `FilterBar`, `FilterDropdown`, `ExportButton('app-events')`, `StateChip`, `timeAgo`, `eyebrowText`, `AdminCard`, `AdminPage`, `AdminPageHeader`.
- Produces these top-level functions in `app_activity_screen.dart`; Task 4 uses them:
  - `(String, ChipTone) eventKind(String? type)` returns Feature, Error, Security or Account, with the tones from Global Constraints.
  - `String eventText(Json e)` says what happened. The text for each type:

    | Type | Text |
    |---|---|
    | `pdf_download` | Downloaded the PDF plan |
    | `share_image` | Shared the before/after image |
    | `share_pdf` | Shared the PDF plan |
    | `share_text` | Shared the design as text |
    | `ikea_tap` | Opened an IKEA link |
    | `paywall_open` | Opened the Pro offer |
    | `design_saved` | Saved a design |
    | `app_error` | App error |
    | `login_failed` | Wrong password |
    | `password_reset_request` | Asked for a password reset |
    | `account_deleted` | Account deleted by {the user\|an admin}, {n} designs (from `meta.by` and `meta.designs`) |

  - `String eventUser(Json e)` returns the populated name. Otherwise it returns `'Deleted user'` for `account_deleted` and `'(no account)'` for anything else.
  - `String platformText(Object? platform, Object? version)` returns Web, Android, iOS or Unknown, plus ` · <version>` when the version is non-empty.
- Produces: `AppActivityScreen({ String? userId, String? userName, ValueChanged<String>? onOpenUser })`.
- Produces: `StackedBarChart(..., tooltips: List<String>?)`. When it is given, `tooltips[i]` replaces the rendered/text-only message.
- `AdminHome` gets this state:
  - `({String id, String name})? _activityUser` and `String? _focusUserId`. `_go` clears both.
  - `_openActivityFor(id, name)` sets `_activityUser` and switches the section to App activity.
  - `_openUser(id)` sets `_focusUserId` and switches the section to Users.
  - The Users case becomes `UsersScreen(focusUserId: _focusUserId, onSeeActivity: _openActivityFor)`. Task 4 adds those parameters, so this task only wires what exists; Task 4 adds the Users wiring.

**Page layout, top to bottom:**

1. `AdminPageHeader(eyebrow: 'Monitor', title: 'App activity', actions: [ExportButton('app-events')])`.
2. An `AdminCard` with:
   - the eyebrow "Daily active users · last 30 days";
   - `StackedBarChart([(n, 0) …], tooltips: ['d MMM: n active'], height: 140)`;
   - under the chart: `Today {activeToday} · this week {active7} · this month {active30} of {totalUsers} users`.
3. Five tiles, in a `Wrap` or a row like the Overview KPI strip (eyebrow, big value, sub line):
   - **Active today:** `activeToday`; sub `of {totalUsers} users`.
   - **Platform:** `{web%}% web`; sub `{android%}% Android · latest {versions[0].version}`. Leave out "latest" when `versions` is empty. The percentages are shares of users active in the last 30 days (`platforms` values summed), rounded. Show `—` when the sum is 0.
   - **Most used feature:** the top feature's name (`IKEA taps`, `PDF downloads`, `Shares`, `Pro offer opens`), or `—` when all are 0. Sub: `IKEA {n} · PDF {n} · Share {n} · Pro offer {n} · 7 days`.
   - **App errors:** `errors.count`; sub `{errors.users} users affected · 7 days`.
   - **Sign-in & security:** `security.login_failed`; sub `wrong passwords · {reset} resets · {deleted} accounts deleted · 7 days`.
4. `FilterBar` with:
   - `ChoiceChip`s in the Generations style: All / Used a feature / Errors / Sign-in & security / Account deleted, for `''` / `feature` / `error` / `security` / `deleted`;
   - a platform `FilterDropdown`: `('', 'All platforms')`, web, android, ios;
   - a days `FilterDropdown`: `('7','Last 7 days')` (the default), `('1','Last 24 hours')`, `('30','Last 30 days')`, `('90','Last 90 days')`;
   - when `userId` is set, `InputChip(label: Text('User: $userName'), onDeleted: …)`. Deleting it clears the user filter and reloads.
5. The feed, using `PagedList` with `listPath '/api/admin/app-activity'` and a `listQuery` of group, platform, days and userId.
   - Columns:
     - **When:** `timeAgo`, width 110.
     - **User:** `eventUser`, flex 2.
     - **What happened:** an `eventKind` StateChip plus `eventText`, flex 3.
     - **Details:** `label`, one line with ellipsis, flex 3.
     - **Platform:** `platformText`, width 140.
   - `onSelect`: when `userId` is a Map, call `onOpenUser(userId['_id'])`; otherwise do nothing.
   - Empty text: `'No app activity matches these filters.'`

The summary loads once in `initState`, separately from the feed. If it fails, an `ErrorPanel` with retry takes the place of the chart and tiles, and the feed still loads.

- [ ] **Step 1: Write the failing widget tests.** Use `pumpAdmin` with a `MockClient`, and record the request URLs.
  - The summary stub has 30 days with n = 2 today, `platforms {web: 3, android: 1, ios: 0, unknown: 0}`, versions `[{version:'1.0.1+2', n:1}]`, `features {ikea_tap: 4, …}` and `errors {count: 3, users: 2}`.
  - The feed stub has 3 rows:
    - `ikea_tap` by `{_id:'u1', name:'Aina Rahman'}`;
    - `app_error` with `userId: null`;
    - `account_deleted` with `meta {by:'admin', designs: 2}`.

  The tests:
  - `'shows the chart caption, tiles and feed rows'` expects:
    - `Today 1 · this week …` (with the stub's values);
    - `75% web`, `IKEA taps`, `2 users affected · 7 days`;
    - `Opened an IKEA link`, `(no account)`, `Deleted user`, `Account deleted by an admin, 2 designs`;
    - the `Feature`, `Error` and `Account` tags.
  - `'filter chips and dropdowns change the feed query'`: tap `Errors`, and the last feed URL has `group=error`. Choose `Last 30 days`, and it has `days=30`.
  - `'a userId filter shows a clearable chip'`: pump `AppActivityScreen(userId: 'u1', userName: 'Aina Rahman')`. The first feed URL has `userId=u1`, and `User: Aina Rahman` shows. Tap its delete icon, and the next feed URL has no `userId`.
  - `'tapping a row with a user opens that user; a row without one does nothing'`: capture `onOpenUser`. Tapping the Aina row gives `'u1'`; tapping the `(no account)` row leaves it unchanged. Tap rows by position or by text, not by semantics label (a lesson from round 3).
  - `'a failed summary still shows the feed'`: the summary returns 500. The error panel shows, and so does `Opened an IKEA link`.
  - In `admin_shell_test.dart`, `'the menu lists App activity right after Overview'`: the same `dy` comparison as the IKEA-cache test, checking that App activity is above API usage.

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/admin/app_activity_screen_test.dart test/admin/admin_shell_test.dart`
Expected: FAIL to compile, because `app_activity_screen.dart` is missing.

- [ ] **Step 3: Implement** the `tooltips` parameter, the section (enum, label, icon, group entry), the screen, and the `AdminHome` case `AdminSection.appActivity => AppActivityScreen(userId: _activityUser?.id, userName: _activityUser?.name, onOpenUser: _openUser)`.

- [ ] **Step 4: Run the admin tests and analyze**

Run: `flutter test test/admin && flutter analyze`
Expected: all pass, and "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add lib/admin test/admin lib/admin_main.dart
git commit -m "Admin console: App activity page"
```

### Task 4: Users last active and recent activity

**Files:**
- Modify: `lib/admin/screens/users_screen.dart`, `lib/admin_main.dart`
- Test: `test/admin/users_screen_test.dart`

**Interfaces:**
- Consumes: `eventKind`, `eventText` and `platformText` from Task 3; `recentActivity` and `failedLogins30d` from Task 2; `AdminHome._openActivityFor` and `_focusUserId` from Task 3.
- Produces: `UsersScreen({ String? focusUserId, void Function(String id, String name)? onSeeActivity })`.
- Produces: top-level `bool isQuiet(Json u, DateTime now)`. It is true when `lastActiveAt` parses and is 14 or more days before `now`, and false when it is missing.

**Changes:**

- **Table:** a `Last active` column (key `lastActive`, width 120).
  - It shows `timeAgo(u['lastActiveAt'], now)`, or `—` when the value is missing, followed by a muted `quiet` when `isQuiet`.
  - `sortValue: '${u['lastActiveAt'] ?? ''}'`. Sorting is client-side, like Joined and Designs.
  - *Decision:* the spec's server-side `lastActiveAt` sort key is not built. Every other column sorts the loaded page only, and one server-sorted column would behave differently from its neighbours.
- **Panel lines:** these `DetailLine`s go below `Joined`:
  - `Last active`: `timeAgo`, or `Not recorded yet`.
  - `Platform · app version`: `platformText(lastPlatform, lastAppVersion)`, or `—` when `lastPlatform` is empty.
  - `Wrong passwords · 30 days`: `failedLogins30d`, shown once `_detail` has loaded.
- **Recent activity:** after "Their designs", a `Recent activity` eyebrow with up to 10 rows. Each row shows `timeAgo · eventText` and its `eventKind` chip; with no rows it says `No app activity yet.` Below them is a `TextButton('See all activity →')` that calls `onSeeActivity(id, name)`.
- **Focus:** when `focusUserId` is set, `initState` loads `/api/admin/users/<id>`, then selects `detail['user']` with that detail. Select only after the detail arrives, so the panel never shows `null` for the name while loading.
- **Wiring:** `AdminHome` passes `focusUserId: _focusUserId, onSeeActivity: _openActivityFor`.

- [ ] **Step 1: Write the failing tests** in `users_screen_test.dart`.
  - Extend `aina()` with `'lastActiveAt'` (20 days ago, ISO), `'lastPlatform': 'android'` and `'lastAppVersion': '1.0.1+2'`.
  - Extend the detail stub with `'recentActivity': [{'type': 'pdf_download', 'createdAt': <now−1h>}]` and `'failedLogins30d': 2`.

  The tests:
  - `'last active column shows time ago and a quiet mark after 14 days'`: expect `quiet`. `isQuiet` is true for 14 days, false for 13 days, and false for null.
  - `'the panel shows last active, platform, wrong passwords and recent activity'`: select the row, then expect `Android · 1.0.1+2`, `Wrong passwords · 30 days` with `2`, and `Downloaded the PDF plan`.
  - `'See all activity calls back with the user'`: tapping it gives `('u1', 'Aina Rahman')`.
  - `'focusUserId opens that user's panel'`: pump `UsersScreen(focusUserId: 'u1')`. Expect a `GET /api/admin/users/u1` call, and the panel shows `aina@example.com`.

- [ ] **Step 2: Run them and see them fail**

Run: `flutter test test/admin/users_screen_test.dart`
Expected: FAIL, with `isQuiet` undefined and the texts not found.

- [ ] **Step 3: Implement** the changes above and the `AdminHome` Users case.

- [ ] **Step 4: Run all Flutter tests and analyze**

Run: `flutter test && flutter analyze`
Expected: all pass (376 plus the new tests), and "No issues found!".

- [ ] **Step 5: Commit**

```bash
git add lib/admin lib/admin_main.dart test/admin
git commit -m "Admin console: last active and recent activity in Users"
```

### Task 5: Review, PR, deploy and live check

- [ ] **Step 1: Review.** Run a whole-branch review (the final reviewer from the execution skill). Fix what it finds, re-run `cd backend && npm test`, `flutter test` and `flutter analyze`, and commit.
- [ ] **Step 2: Open the PR.** Push `admin-round-4-pr2` and open a PR titled "Admin round 4, PR 2: App activity console". **Merge only when the user says so.**
- [ ] **Step 3: Deploy the backend.**
  - Use PowerShell in `C:\Users\naabe\forgeroom\backend`. Check that `railway status` says Project forgeroom, then run `railway up --service backend --ci`.
  - Verify a behaviour change: `curl -s -o /dev/null -w "%{http_code}" https://api.forgeroom.naabel.com/api/admin/app-activity/summary` must give **401**. Before the deploy it gives 404.
- [ ] **Step 4: Deploy the admin console.**
  - Delete `build/admin_deploy`, then run `flutter build web --release -t lib/admin_main.dart --dart-define=API_BASE_URL=https://api.forgeroom.naabel.com --output build/admin_deploy`.
  - Check that `build/admin_deploy/main.dart.js` exists.
  - Copy `assets/admin/forge_mark.svg` to `favicon.svg`, and set the favicon link and the title "ForgeRoom Admin" in `index.html`.
  - From `backend/`, run `railway up ..\build\admin_deploy --path-as-root --no-gitignore --service admin --ci`.
  - Verify: the md5 of the live `main.dart.js` (cache-busted) matches the local one.
- [ ] **Step 5: Live check, no AI tokens.** Ask the user before signing an admin token, as in round 3.
  1. Register a temp `@example.com` user.
  2. With its token and `X-App-Platform: web`, `POST /api/events` for `share_text`, `pdf_download`, `ikea_tap` (label `=test`) and `paywall_open`.
  3. Make one wrong-password login.
  4. In Playwright, open the console and check:
     - the App activity tiles, chart and feed show these events;
     - the Errors and Sign-in chips filter the feed;
     - the user's Users panel shows Last active, Platform and Recent activity;
     - See all activity filters the feed;
     - the CSV has the `'=test` label.
  5. Delete the user from the console. An `Account deleted by an admin` row appears with "Deleted user". Confirm the temp user is gone.
  6. Save the evidence (screenshots, script, `RESULT.md`) to `forgeroom-testers/test-reports/fix-evidence/2026-12-08_admin-r4-pr2-console/`, and push it.
