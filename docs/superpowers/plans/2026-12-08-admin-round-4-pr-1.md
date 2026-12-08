# Admin round 4, PR 1: App activity recording Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Record app activity (last active, in-app events, platform/version, app errors, sign-in problems, deleted accounts) into one `AppEvent` collection, from the backend and the Flutter app, ready for the PR 2 console page.

**Architecture:** One Mongoose model `AppEvent` (90-day TTL) plus three `User` fields. A small backend helper module (`utils/appEvents.js`) holds header parsing, email masking, Malaysian-day maths and the fire-and-forget writers. `authRequired` stamps "last active", a new `POST /api/events` takes batches from the app, and existing routes write the server-only events. In Flutter, a static `EventLog` queue batches events and error reports, and every request carries `X-App-Platform` / `X-App-Version`.

**Tech Stack:** Node/Express/Mongoose, `node --test` + `node:assert`; Flutter/Dart, `flutter_test`, `http`.

**Spec:** [docs/superpowers/specs/2026-12-08-admin-round-4-app-activity-design.md](../specs/2026-12-08-admin-round-4-app-activity-design.md)

## Global Constraints

- Branch `admin-round-4`. No new packages, backend or Flutter.
- `AppEvent.type` enum, exactly: app-sent `pdf_download`, `share_image`, `share_pdf`, `share_text`, `ikea_tap`, `paywall_open`, `app_error`; server-only `active`, `design_saved`, `login_failed`, `password_reset_request`, `account_deleted`.
- `platform` enum `web`, `android`, `ios`, `unknown`; `appVersion` max 20 chars; `label` max 200 chars (truncate, never reject); TTL **90 days** on `createdAt`.
- Indexes: `{createdAt: -1}` with TTL, `{userId: 1, createdAt: -1}`, `{type: 1, createdAt: -1}`.
- "Last active" throttle: **5 minutes**. "Day" = Malaysian calendar day (Asia/Kuala_Lumpur = UTC+8, no DST).
- `POST /api/events`: 1–20 events per call; invalid items dropped; server-only types refused; without a valid token only `app_error` is kept.
- Tracking is fire-and-forget: it never throws into a request or the UI and never blocks it. A failed write is logged (`console.error('[appEvents] …')`) and ignored.
- Never store IPs, device IDs, room photos, passwords, design text beyond a title, or a full email address in an event. `account_deleted` keeps no user ID, name or email.
- App errors: the same message at most once a minute, at most 20 per app session.
- Privacy sentence, appended to the "What We Collect" body: *"We also record app activity: which features you use (such as PDF downloads, shares and shop links), your device type and app version, and error reports. We keep it for 90 days to support and improve the app."* `legalLastUpdated` stays "December 2026".
- Backend tests never touch Mongo: stub `AppEvent.create`, `AppEvent.insertMany`, `AppEvent.deleteMany` and `User.updateOne` in each test file's `before` (otherwise Mongoose buffers each call for 10 s).
- No AI tokens in any check.

## Review Focus

1. **Expired or invalid token on `POST /api/events`** (a stale session on the sign-in screen): treated as anonymous, `app_error` still saved, never a 401. Test in Task 3.
2. **Error loop**: one error repeating every frame, or an error whose `toString()` throws: at most one per minute per message, 20 per session, and the hook never throws. Test in Task 6.
3. **Backend down or offline**: a failed or throwing send drops the batch; the queue never grows past 50 events. Test in Task 6.
4. **Admin console calls** (no `X-App-Platform`) never stamp `lastActiveAt`; a junk or 500-char `X-App-Version` becomes `''`. Tests in Tasks 1 and 2.
5. **A failed `account_deleted` write after the user is gone** must not turn the delete into a 500. Test in Task 4.

---

### Task 1: `AppEvent` model, `User` fields, `utils/appEvents.js`

**Files:**
- Create: `backend/models/AppEvent.js`
- Create: `backend/utils/appEvents.js`
- Modify: `backend/models/User.js` (add fields)
- Test: `backend/test/app-events.test.js`

**Interfaces:**
- Produces (`utils/appEvents.js`):
  - `CLIENT_TYPES: string[]` (the 7 app-sent types), `SERVER_TYPES: string[]` (the 5 server-only types)
  - `clientInfo(req) -> {platform, appVersion}`: reads `x-app-platform` (allow-list, else `'unknown'`) and `x-app-version` (`/^[\w.+-]{1,20}$/`, else `''`)
  - `maskEmail(email: any) -> string`: `'a***@gmail.com'` (lower-cased); anything without a local part and a domain → `'***'`
  - `myDay(date: Date) -> 'YYYY-MM-DD'`: `new Date(date.getTime() + 8 * 3600e3).toISOString().slice(0, 10)`
  - `logEvent(req | null, {userId?, type, label?, designId?, meta?}) -> void`: adds `clientInfo(req)` (`unknown`/`''` when `req` is null), truncates `label` to 200, calls `AppEvent.create(...).catch(log)`, all inside `try/catch` so a synchronous throw is swallowed too
- Produces (models): `AppEvent` with the spec's Data table fields (`timestamps: { createdAt: true, updatedAt: false }`, pattern `models/AuditLog.js`); `User.lastActiveAt` (Date, `index: true`, default null), `User.lastPlatform` (String, default `''`), `User.lastAppVersion` (String, default `''`).

- [ ] **Step 1: Write the failing tests** in `backend/test/app-events.test.js`:

```js
test('clientInfo allow-lists platform and caps version', () => {
  const r = (h) => ({ headers: h });
  assert.deepEqual(clientInfo(r({ 'x-app-platform': 'android', 'x-app-version': '1.0.0+1' })), { platform: 'android', appVersion: '1.0.0+1' });
  assert.deepEqual(clientInfo(r({ 'x-app-platform': 'windows', 'x-app-version': 'x'.repeat(500) })), { platform: 'unknown', appVersion: '' });
  assert.deepEqual(clientInfo(r({ 'x-app-version': '<script>' })), { platform: 'unknown', appVersion: '' });
  assert.deepEqual(clientInfo(r({})), { platform: 'unknown', appVersion: '' });
});

test('maskEmail never returns the full address', () => {
  assert.equal(maskEmail('Aisyah@Gmail.com'), 'a***@gmail.com');
  for (const bad of ['', 'no-at-sign', '@x.com', 'a@', null, {}, 42]) assert.equal(maskEmail(bad), '***');
});

test('myDay uses Malaysian time', () => {
  assert.equal(myDay(new Date('2026-12-08T15:59:00Z')), '2026-12-08');
  assert.equal(myDay(new Date('2026-12-08T16:00:00Z')), '2026-12-09');
});

test('logEvent truncates the label, adds client info, and never throws', () => {
  const docs = [];
  AppEvent.create = async (d) => docs.push(d);
  logEvent({ headers: { 'x-app-platform': 'web' } }, { type: 'design_saved', label: 'x'.repeat(300) });
  assert.equal(docs[0].label.length, 200);
  assert.equal(docs[0].platform, 'web');
  AppEvent.create = () => { throw new Error('sync'); };
  assert.doesNotThrow(() => logEvent(null, { type: 'account_deleted' }));
  AppEvent.create = async () => { throw new Error('async'); };
  assert.doesNotThrow(() => logEvent(null, { type: 'account_deleted' }));
});

test('AppEvent has the TTL, the three indexes and the enums', () => {
  const idx = AppEvent.schema.indexes();
  assert.ok(idx.some(([k, o]) => k.createdAt === -1 && o.expireAfterSeconds === 90 * 24 * 3600));
  assert.ok(idx.some(([k]) => k.userId === 1 && k.createdAt === -1));
  assert.ok(idx.some(([k]) => k.type === 1 && k.createdAt === -1));
  assert.ok(new AppEvent({ type: 'active', platform: 'mac' }).validateSync());
  assert.ok(new AppEvent({ type: 'page_view' }).validateSync());
});
```

- [ ] **Step 2: Run to see them fail**
Run: `cd backend && node --test test/app-events.test.js`
Expected: FAIL, `Cannot find module '../utils/appEvents'`.

- [ ] **Step 3: Implement** the model, the three `User` fields and `utils/appEvents.js` to the interfaces above.

- [ ] **Step 4: Run to see them pass**
Run: `cd backend && node --test test/app-events.test.js` → PASS; then `npm test` → all pass.

- [ ] **Step 5: Commit**
`git add backend/models/AppEvent.js backend/models/User.js backend/utils/appEvents.js backend/test/app-events.test.js && git commit -m "Backend: AppEvent model and app event helpers"`

---

### Task 2: "Last active" stamp in `authRequired`

**Files:**
- Modify: `backend/utils/appEvents.js` (add `touchActive`)
- Modify: `backend/middleware/auth.js` (call it)
- Test: `backend/test/app-events.test.js`, `backend/test/api.test.js`

**Interfaces:**
- Consumes: `clientInfo`, `myDay`, `AppEvent`, `User` (Task 1).
- Produces: `touchActive(req, now = new Date()) -> Promise<void>`, never rejects.

Rules for `touchActive`:
- Return at once unless `req.headers['x-app-platform']` is present and `req.user` is set.
- `last = req.user.lastActiveAt`; return if `last && now - last < 5 * 60 * 1000`.
- `await User.updateOne({ _id: req.user._id }, { $set: { lastActiveAt: now, lastPlatform, lastAppVersion } })` with values from `clientInfo(req)`.
- If `!last || myDay(last) !== myDay(now)`, also `await AppEvent.create({ userId: req.user._id, type: 'active', platform, appVersion })`.
- Whole body in `try/catch` → `console.error('[appEvents] touchActive', err.message)`.

In `authRequired`, after `req.user = user;` and before `next()`: `touchActive(req);` (not awaited).

- [ ] **Step 1: Write the failing tests**

```js
test('touchActive: needs the app header, throttles 5 min, one active event per Malaysian day', async () => {
  const updates = []; const events = [];
  User.updateOne = async (_q, u) => updates.push(u.$set);
  AppEvent.create = async (d) => events.push(d);
  const user = { _id: 'u1', lastActiveAt: null };
  const req = (h = { 'x-app-platform': 'web', 'x-app-version': '1.0.0+1' }) => ({ headers: h, user });
  const t0 = new Date('2026-12-08T02:00:00Z'); // 10:00 MYT

  await touchActive(req({}), t0);                                  // admin console: no header
  assert.equal(updates.length, 0);

  await touchActive(req(), t0);                                    // first ever
  assert.equal(updates.length, 1); assert.equal(events.length, 1);
  assert.deepEqual(updates[0], { lastActiveAt: t0, lastPlatform: 'web', lastAppVersion: '1.0.0+1' });
  user.lastActiveAt = t0;

  await touchActive(req(), new Date(t0.getTime() + 4 * 60e3));    // inside 5 min
  assert.equal(updates.length, 1);

  const t1 = new Date(t0.getTime() + 6 * 60e3);                    // same day, after 5 min
  await touchActive(req(), t1);
  assert.equal(updates.length, 2); assert.equal(events.length, 1);
  user.lastActiveAt = t1;

  await touchActive(req(), new Date('2026-12-08T16:30:00Z'));      // 00:30 MYT next day
  assert.equal(events.length, 2); assert.equal(events[1].type, 'active');

  User.updateOne = async () => { throw new Error('db down'); };
  user.lastActiveAt = null;
  await assert.doesNotReject(touchActive(req(), t0));
});
```

In `api.test.js` `before`: add `User.updateOne = async () => ({});` and the `AppEvent` stubs (Global Constraints). Add one route test: `/api/feedback` with `'X-App-Platform': 'android'` for a user whose `lastActiveAt` is null calls the stubbed `User.updateOne` once (wait ~20 ms, since it isn't awaited); without the header, zero calls.

- [ ] **Step 2: Run** `cd backend && node --test test/app-events.test.js test/api.test.js` → FAIL (`touchActive is not a function`).
- [ ] **Step 3: Implement** `touchActive` and the one-line call in `authRequired`.
- [ ] **Step 4: Run** `cd backend && npm test` → all pass.
- [ ] **Step 5: Commit** `git add backend/utils/appEvents.js backend/middleware/auth.js backend/test && git commit -m "Backend: stamp last active from app requests"`

---

### Task 3: `POST /api/events`

**Files:**
- Create: `backend/routes/events.js`
- Modify: `backend/middleware/auth.js` (add `optionalUser`)
- Modify: `backend/server.js` (require + mount after `/api/designs`: `app.use('/api/events', eventRoutes)`)
- Test: `backend/test/events.test.js` (harness copied from `api.test.js` lines 1–51: env vars, `app.listen(0)`, stubs; `inserted` collects what the stubbed `AppEvent.insertMany` receives)

**Interfaces:**
- Consumes: `CLIENT_TYPES`, `clientInfo` (Task 1), `AppEvent`.
- Produces: `optionalUser(req) -> Promise<User | null>` in `middleware/auth.js`, exported: the same checks as `authRequired` (bearer, `jwt.verify`, user exists, `tokenVersion` matches, not suspended), returning `null` on any failure; it never sends a response.
- Route contract, body `{events: [{type, label?, designId?}]}`:
  - `events` not an array, empty, or longer than 20 → `400 {error}`.
  - Keep an item only if it is an object, its `type` is in `CLIENT_TYPES`, and the user is known or `type === 'app_error'`. `label` → `label.slice(0, 200)` when a string, else omitted; `designId` kept only if `mongoose.isValidObjectId(designId)`.
  - Each doc: `{ userId: user?._id ?? null, type, label, designId, ...clientInfo(req) }`. `await AppEvent.insertMany(docs)` when `docs.length`.
  - `200 {saved: docs.length}`.

- [ ] **Step 1: Write the failing tests**

```js
test('signed-in batch keeps client types, drops server-only and junk', async () => {
  inserted.length = 0;
  const res = await post('/api/events', { events: [
    { type: 'share_text', label: 'Warm Japandi' },
    { type: 'ikea_tap', label: 'x'.repeat(300), designId: 'not-an-id' },
    { type: 'active' }, { type: 'login_failed' }, { type: 'nope' }, 'garbage', null,
  ] }, { ...auth, 'X-App-Platform': 'android', 'X-App-Version': '1.0.0+1' });
  assert.equal(res.status, 200);
  assert.deepEqual(await res.json(), { saved: 2 });
  assert.equal(String(inserted[0].userId), USER_ID);
  assert.equal(inserted[0].platform, 'android');
  assert.equal(inserted[1].label.length, 200);
  assert.equal(inserted[1].designId, undefined);
});

test('batch size must be 1 to 20', async () => {
  for (const events of [undefined, 'x', [], Array(21).fill({ type: 'share_text' })]) {
    assert.equal((await post('/api/events', { events })).status, 400);
  }
  assert.equal((await post('/api/events', { events: Array(20).fill({ type: 'share_text' }) })).status, 200);
});

test('no token or a bad token: only app_error is kept, with no userId', async () => {
  for (const headers of [{}, { Authorization: 'Bearer not-a-jwt' }]) {
    inserted.length = 0;
    const res = await post('/api/events', { events: [{ type: 'app_error', label: 'boom' }, { type: 'pdf_download' }] }, headers);
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { saved: 1 });
    assert.equal(inserted[0].type, 'app_error');
    assert.equal(inserted[0].userId, null);
  }
});
```

- [ ] **Step 2: Run** `cd backend && node --test test/events.test.js` → FAIL (404).
- [ ] **Step 3: Implement** `optionalUser`, `routes/events.js` and the mount.
- [ ] **Step 4: Run** `cd backend && npm test` → all pass.
- [ ] **Step 5: Commit** `git add backend/routes/events.js backend/middleware/auth.js backend/server.js backend/test/events.test.js && git commit -m "Backend: POST /api/events for app activity"`

---

### Task 4: Server-written events

**Files:**
- Modify: `backend/routes/designs.js` (`POST /`)
- Modify: `backend/routes/auth.js` (`/login`, `/forgot-password/request-otp`)
- Modify: `backend/routes/admin.js:204` (`deleteAccount(target, 'admin')`)
- Modify: `backend/utils/deleteAccount.js`
- Test: `backend/test/api.test.js`

**Interfaces:**
- Consumes: `logEvent`, `maskEmail` (Task 1).
- Produces: `deleteAccount(user, by = 'self') -> Promise<number>` (unchanged return).

Writes:
- `POST /api/designs`, after create: `logEvent(req, { userId: req.userId, type: 'design_saved', label: design.title, designId: design._id })`.
- `/login`, both 401 paths: `logEvent(req, { userId: user?._id ?? null, type: 'login_failed', label: maskEmail(email) })`.
- `/forgot-password/request-otp`, after `sendOtpEmail` succeeds: `logEvent(req, { userId: user._id, type: 'password_reset_request', label: maskEmail(normalized) })`.
- `deleteAccount`: `await AppEvent.deleteMany({ userId: id })` alongside the other deletes (before `User.deleteOne`); after `User.deleteOne`, `logEvent(null, { type: 'account_deleted', meta: { by, designs: n } })`.

- [ ] **Step 1: Write the failing tests** in `api.test.js` (`events` collects what the stubbed `AppEvent.create` receives; reset it at the start of each test):

```js
test('wrong password and unknown email log a masked login_failed', async () => {
  const { findOne } = User;
  events.length = 0;
  User.findOne = async ({ email }) => (email === 'aisyah@gmail.com'
    ? { _id: USER_ID, status: 'active', verifyPassword: async () => false } : null);
  try {
    await post('/api/auth/login', { email: 'Aisyah@Gmail.com', password: 'bad' }, {});
    await post('/api/auth/login', { email: 'ghost@x.co', password: 'bad' }, {});
    assert.deepEqual(events.map((e) => [e.type, String(e.userId), e.label]),
      [['login_failed', USER_ID, 'a***@gmail.com'], ['login_failed', 'null', 'g***@x.co']]);
    assert.ok(!JSON.stringify(events).includes('aisyah@gmail.com'));
  } finally { User.findOne = findOne; }
});
```

  Place this test **before** `'password routes lock an IP out…'` so the limiter doesn't 429 it.
  - Extend `'POST /api/designs ignores a client-supplied rating'`: `events` has one `{ type: 'design_saved', label: 'T' }`.
  - New `'request-otp logs password_reset_request only after the email is sent'`: stub `User.findOne`, `Otp.deleteMany`, `Otp.hashCode`, `Otp.create`. `routes/auth.js` destructures `sendOtpEmail` at load, so drive the mailer through env + `global.fetch` (pattern: `test/mailer.test.js`): `RESEND_API_KEY = ''` → the send throws → 500 and no event; then `RESEND_API_KEY = 're_test'`, `MAIL_FROM` set, and `global.fetch` answering `https://api.resend.com/emails` with 200 while passing every other URL to the real fetch (the test's own requests use it) → one event with label `'a***@gmail.com'`. Restore both in `finally`.
  - Update `'DELETE /api/auth/me … wipes the account'`: add `AppEvent` to `models` so the expected wiped list becomes `['AppEvent', 'Design', 'Feedback', 'Generation', 'Image', 'Otp', 'SupportMessage', 'User']`; after the successful delete, the last `events` entry deep-equals `{ type: 'account_deleted', meta: { by: 'self', designs: 0 }, platform: 'unknown', appVersion: '' }` (no `userId`, no label). Then with `AppEvent.create = async () => { throw new Error('x'); }` a second delete still returns 200 (Review Focus 5).

- [ ] **Step 2: Run** `cd backend && node --test test/api.test.js` → the new assertions FAIL.
- [ ] **Step 3: Implement** the writes above.
- [ ] **Step 4: Run** `cd backend && npm test` → all pass (add the `AppEvent` stubs to `admin.test.js` / `billing.test.js` `before` only if a test there reaches a logged path).
- [ ] **Step 5: Commit** `git add backend && git commit -m "Backend: log design saves, failed sign-ins, reset requests and deleted accounts"`

---

### Task 5: App platform and version headers

**Files:**
- Create: `lib/services/app_info.dart`
- Modify: `lib/services/auth_service.dart` (`authHeaders()` ~line 261, and the six `{'Content-Type': 'application/json'}` maps at ~lines 47–133)
- Test: `test/app_info_test.dart`

**Interfaces:**
- Produces:
  - `const String appVersion = '1.0.0+1';` with a comment: keep equal to `version:` in `pubspec.yaml`
  - `String get appPlatform`: `'web'` if `kIsWeb`, else `'android'` / `'ios'` from `defaultTargetPlatform`, else `'unknown'`
  - `Map<String, String> get appHeaders` → `{'X-App-Platform': appPlatform, 'X-App-Version': appVersion}`
- `authHeaders()` spreads `...appHeaders`; the unauthenticated auth calls use `{'Content-Type': 'application/json', ...appHeaders}` so `login_failed` gets the platform.

- [ ] **Step 1: Write the failing tests**

```dart
test('appVersion matches pubspec.yaml', () {
  final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
  expect(line.split(':').last.trim(), appVersion);
});
test('authHeaders carries platform and version', () {
  final h = AuthService().authHeaders();
  expect(h['X-App-Version'], appVersion);
  expect(h['X-App-Platform'], isIn(['web', 'android', 'ios', 'unknown']));
});
```

- [ ] **Step 2: Run** `flutter test test/app_info_test.dart` → FAIL (missing file).
- [ ] **Step 3: Implement** `app_info.dart` and the header changes.
- [ ] **Step 4: Run** `flutter test` → all pass; `flutter analyze` → no new issues.
- [ ] **Step 5: Commit** `git add lib/services/app_info.dart lib/services/auth_service.dart test/app_info_test.dart && git commit -m "App: send platform and app version headers"`

---

### Task 6: `EventLog` queue and error hooks

**Files:**
- Create: `lib/services/event_log.dart`
- Modify: `lib/main.dart` (start, flush on background, error hooks)
- Test: `test/event_log_test.dart`

**Interfaces:**
- Consumes: `AuthService.authHeaders()` (Task 5), `AppConstants.apiBaseUrl`.
- Produces (static members of `class EventLog`):
  - `void start(AuthService auth)`: enables sending. Before `start`, `add` only queues, with no timers, so widget tests can read `pending`.
  - `void add(String type, {String? label, String? designId})`: never throws; omits null fields. Queue cap **50** (extra events dropped). After `start`: reaching 10 queued → `flush()`; otherwise starts a one-shot 10 s `Timer` if none is pending.
  - `void addError(Object error)`: label = first line of `error.toString()`, max 200 chars; the same label at most once per minute (by `clock()`), at most 20 per session; whole body in `try/catch`, so a throwing `toString()` is dropped.
  - `Future<void> flush()`: no-op before `start` or when empty; takes up to 20 events, `post(Uri.parse('${AppConstants.apiBaseUrl}/api/events'), headers: auth.authHeaders(), body: jsonEncode({'events': batch}))`; any error or non-2xx drops that batch; never throws.
  - `@visibleForTesting static List<Map<String, dynamic>> get pending`
  - `@visibleForTesting static void reset()`: clears queue, timer, throttle state and `start`; restores `post` and `clock`.
  - `@visibleForTesting static Future<http.Response> Function(Uri url, {Map<String, String>? headers, Object? body}) post` (default `http.post`)
  - `@visibleForTesting static DateTime Function() clock` (default `DateTime.now`)
- `main.dart`:
  - after `auth.loadSession()`: `EventLog.start(auth);`
  - `final prev = FlutterError.onError; FlutterError.onError = (d) { EventLog.addError(d.exception); prev?.call(d); };`
  - `PlatformDispatcher.instance.onError = (e, _) { EventLog.addError(e); return false; };` (`false` keeps the default reporting)
  - `didChangeAppLifecycleState`: also `if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) EventLog.flush();`

- [ ] **Step 1: Write the failing tests** (`tearDown(EventLog.reset)`):

```dart
test('add before start only queues', () {
  EventLog.add('share_text', label: 'T', designId: 'd1');
  expect(EventLog.pending, [{'type': 'share_text', 'label': 'T', 'designId': 'd1'}]);
});

test('queue is capped at 50', () {
  for (var i = 0; i < 80; i++) EventLog.add('share_text');
  expect(EventLog.pending.length, 50);
});

test('flush sends at most 20 per call and drops failed batches', () async {
  final sizes = <int>[];
  EventLog.post = (url, {headers, body}) async {
    sizes.add((jsonDecode(body as String)['events'] as List).length);
    return http.Response('{}', 500);
  };
  for (var i = 0; i < 25; i++) EventLog.add('share_text');
  EventLog.start(AuthService());
  await EventLog.flush();
  await EventLog.flush();
  expect(sizes, [20, 5]);
  expect(EventLog.pending, isEmpty);
});

test('a throwing sender never escapes', () async {
  EventLog.post = (url, {headers, body}) => throw Exception('offline');
  EventLog.add('pdf_download');
  EventLog.start(AuthService());
  await expectLater(EventLog.flush(), completes);
  expect(EventLog.pending, isEmpty);
});

test('addError: first line, 200 chars, once a minute, 20 per session, survives a bad toString', () {
  var now = DateTime(2026, 12, 8);
  EventLog.clock = () => now;
  EventLog.addError(Exception('${'x' * 300}\nstack'));
  EventLog.addError(Exception('${'x' * 300}\nstack'));
  expect(EventLog.pending.length, 1);
  expect((EventLog.pending.first['label'] as String).length, 200);
  now = now.add(const Duration(minutes: 2));
  for (var i = 0; i < 30; i++) EventLog.addError('e$i');
  expect(EventLog.pending.length, 20);
  expect(() => EventLog.addError(_BadToString()), returnsNormally);
});

class _BadToString { @override String toString() => throw StateError('no'); }
```

(Events are queued before `start` in the flush tests so no 10 s timer is left pending at test end.)

- [ ] **Step 2: Run** `flutter test test/event_log_test.dart` → FAIL.
- [ ] **Step 3: Implement** `event_log.dart` and the `main.dart` wiring.
- [ ] **Step 4: Run** `flutter test` → all pass; `flutter analyze` → clean.
- [ ] **Step 5: Commit** `git add lib/services/event_log.dart lib/main.dart test/event_log_test.dart && git commit -m "App: EventLog queue and error reporting"`

---

### Task 7: Call sites and Privacy text

**Files:**
- Modify: `lib/widgets/share_design_sheet.dart` (`_shareImage`, `_openPdf`, the "As text" button ~line 205)
- Modify: `lib/screens/pdf_preview_screen.dart` (`_download`, ~line 78)
- Modify: `lib/widgets/product_card.dart` (`_openRetailer`, after the `uri` null check, before `canLaunchUrl`)
- Modify: `lib/widgets/paywall_sheet.dart` (`showPaywall`, first statement)
- Modify: `lib/widgets/legal_content.dart` ("What We Collect" body)
- Test: `test/share_design_sheet_test.dart`, `test/pdf_preview_screen_test.dart`, `test/paywall_test.dart`, new `test/product_card_test.dart`, `test/legal_pro_test.dart`

**Interfaces:**
- Consumes: `EventLog.add`, `EventLog.pending`, `EventLog.reset` (Task 6).

Each `add` is the first statement of its action, before any plugin call, so a plugin failure can't skip it (`r` = the `DesignReport`):

| Where | Call |
|---|---|
| `_shareImage` | `EventLog.add('share_image', label: r.title, designId: r.id)` |
| `_openPdf` | `EventLog.add('share_pdf', label: r.title, designId: r.id)` |
| "As text" | `EventLog.add('share_text', label: r.title, designId: r.id)` |
| `_download` | `EventLog.add('pdf_download', label: r.title, designId: r.id)` |
| `_openRetailer` | `EventLog.add('ikea_tap', label: product.name)` |
| `showPaywall` | `EventLog.add('paywall_open')` |

Privacy: the Global Constraints sentence goes at the end of the "What We Collect" body.

- [ ] **Step 1: Write the failing tests**, `tearDown(EventLog.reset)` in each file. Mock plugin channels with `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler` (pattern: `test/delete_account_dialog_test.dart:77`): `dev.fluttercommunity.plus/share` → `null`, `plugins.flutter.io/url_launcher` → `false`.
  - share sheet: tap "As text" → `EventLog.pending.single` is `{'type': 'share_text', 'label': 'Warm Japandi living room'}`; "Share image" → `share_image`; "PDF plan" → `share_pdf`.
  - PDF preview (with `previewOverride`): tap download → `pdf_download`.
  - product card: product with `retailerLink: 'https://www.ikea.com/my/en/p/x'`, tap → `{'type': 'ikea_tap', 'label': <product name>}`.
  - paywall: `showPaywall(...)` → `paywall_open`.
  - legal: `privacyClauses` "What We Collect" body contains `'We keep it for 90 days to support and improve the app.'`.
- [ ] **Step 2: Run** those test files → FAIL.
- [ ] **Step 3: Implement** the six calls and the Privacy sentence.
- [ ] **Step 4: Run** `flutter test` and `flutter analyze` → all pass, clean.
- [ ] **Step 5: Commit** `git add lib test && git commit -m "App: record shares, PDF, IKEA taps and paywall opens; Privacy text"`

---

### Task 8: Review, PR, deploy, live check (no AI tokens)

- [ ] **Step 1:** Whole-branch review (`superpowers:requesting-code-review`); fix findings; `cd backend && npm test` and `flutter test` green.
- [ ] **Step 2:** Push `admin-round-4`; open a PR "Admin round 4 PR 1: record app activity" against `main` (what is recorded, the privacy line, test counts). Merge only when the user says so.
- [ ] **Step 3:** After merge, deploy the **backend first**, then **web** (commands in memory `forgeroom-deployment`). Android follows CI.
- [ ] **Step 4: Live check** with a temp `@example.com` user and no `/api/ai` calls: seed a design via `POST /api/designs`; with Playwright on the web app, open it, Share → As text, Share → PDF plan → download, tap an IKEA link, open the paywall; one wrong password; one reset request; wait over 10 s for the flush. Then read Mongo: `AppEvent` rows `design_saved`, `share_text`, `share_pdf`, `pdf_download`, `ikea_tap`, `paywall_open`, `login_failed` (masked label), `password_reset_request`, one `active`; the user has `lastActiveAt`, `lastPlatform: 'web'`, `lastAppVersion: '1.0.0+1'`. Delete the user and confirm one `account_deleted` row with `meta.by: 'self'` and no identity, and none of their other events left.
- [ ] **Step 5:** Save evidence (screenshots, Mongo query output, RESULT.md) to `forgeroom-testers/test-reports/fix-evidence/<date>_admin-r4-pr1-recording/`; update memory `admin-round-4-project`.
