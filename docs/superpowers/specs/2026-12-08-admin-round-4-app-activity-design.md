# Admin round 4: App activity (design)

Date: 2026-12-08. Mockups: https://claude.ai/artifact/EgYWRDaeNXCcn5WhRZ23XP. The user picked **A** (one page, one feed) plus the **daily active users chart from B**. The user side panel board applies as drawn.

## Why

The user wants the admin console to be "complete and able to track the main app", with nothing missed, for the PSM demo and report. Today the console sees designs, ratings, generations, payments, support and the IKEA cache. It cannot see:

- who is still using the app;
- what users do inside it (PDF, share, IKEA taps, paywall);
- which platform and version they use;
- app-side errors;
- failed sign-ins and password resets;
- deleted accounts.

Refunds (round 3, item 6) wait for Bayarcash keys and are in `docs/TODO.md`.

## Goals

- **A. Last active:** for each user, plus active today / 7 days / 30 days, and a daily active chart for the last 30 days.
- **B. In-app events:** PDF download, share (image, PDF or text), IKEA link tap and paywall open, recorded per user (the user picked per-user tracking, option 1). Design saves are recorded too, so the feed tells the whole story.
- **C. Platform and app version:** for each user and in totals.
- **D. App errors:** uncaught Flutter errors, per user when signed in.
- **E. Deleted accounts:** a count, and when, with no personal data kept.
- **F. Sign-in security:** wrong passwords and password reset requests.
- **Console:** one new **App activity** page, and more detail in the Users table and side panel.
- **Privacy:** the Privacy Policy says what is recorded and for how long.

## Non-goals

- No third-party analytics or crash service (Firebase, PostHog, Sentry).
- No tracking of every screen view or tap. Only the events listed here are recorded.
- No IP addresses or device IDs.
- No email alerts for app errors. The existing alerts stay as they are.
- No change to the existing admin "Activity log", which records admin actions.

## Anti-goals (a failure even if it works)

- Tracking makes the app slower or breaks a screen. Sending events is fire-and-forget and must never throw or block the UI.
- An error loop floods the database.
- Events store room photos, design text beyond a title, passwords, or a full email of someone who isn't signed in.

## Approaches considered

- **X. One `AppEvent` collection for everything (picked).** One model, one write endpoint, one admin page. Easy to explain in the report. Every event shares one shape, so error details are a short text field.
- **Y. A model per kind** (`ClientError`, `LoginAttempt`, `DeletedAccount`, `AppEvent`). Tidier shapes, but about 3 times the code and 3–4 more menu items. Rejected as too heavy for the PSM ("visible and easy to explain, not heavy", round 3).
- **Z. Third-party services.** Fastest for events and errors, but the data lives outside the console and it adds packages and accounts. Rejected: the supervisor wants to see the user's own admin module.

## Data

### `AppEvent` (new, `backend/models/AppEvent.js`)

| Field | Type | Notes |
|---|---|---|
| `userId` | ObjectId, ref User, nullable, indexed | null for a wrong password on an unknown email, and for `account_deleted` |
| `type` | String enum | see below |
| `platform` | String enum `web`, `android`, `ios`, `unknown` | from the `X-App-Platform` header |
| `appVersion` | String, max 20 | from the `X-App-Version` header |
| `label` | String, max 200 | short human text: a design title, an IKEA product name, an error message, a masked email |
| `designId` | ObjectId, optional | when the event is about one design |
| `meta` | Mixed, small | `account_deleted`: `{by: 'self'\|'admin', designs: n}` |
| `createdAt` | Date | **TTL index: 90 days** |

Indexes: `{createdAt: -1}` with TTL, `{userId: 1, createdAt: -1}`, `{type: 1, createdAt: -1}`.

**Types.** The app may send only the first group. The server writes the rest itself and rejects them from `POST /api/events`.

- **From the app:** `pdf_download`, `share_image`, `share_pdf`, `share_text`, `ikea_tap`, `paywall_open`, `app_error`.
- **Server only:**
  - `active`: one per user per Malaysian day. Hidden from the feed; it drives the daily chart.
  - `design_saved`: written in `POST /api/designs`.
  - `login_failed`
  - `password_reset_request`
  - `account_deleted`

### `User` (new fields)

`lastActiveAt` (Date, indexed), `lastPlatform` (String), `lastAppVersion` (String).

## Backend

1. **Headers.** The app sends `X-App-Platform` and `X-App-Version` on every request. Unknown or missing values become `unknown` and an empty version. The values are length-capped and allow-listed. CORS needs no change: `app.use(cors())` already reflects any request headers.
2. **Last active, in `authRequired`.** Only requests that carry `X-App-Platform` count, so admin console calls never do. After the user loads, if `lastActiveAt` is empty or more than 5 minutes old:
   - update `lastActiveAt`, `lastPlatform` and `lastAppVersion` with one `updateOne`;
   - if the Malaysian calendar day (Asia/Kuala_Lumpur) of the old `lastActiveAt` differs from today's, also insert an `active` event.

   The work is not awaited in the request path. A failure is logged and ignored.

   *My call:* the 5-minute throttle means "last active" can be up to 5 minutes old, which costs at most one write per user every 5 minutes.
3. **`POST /api/events`** (new route `backend/routes/events.js`). Auth is optional:
   - With a valid token, the event gets the `userId`.
   - Without a token, only `app_error` is accepted, so an error on the sign-in screen is still seen.

   Body: `{events: [{type, label?, designId?}]}`, 1–20 per call. Invalid items are dropped and do not fail the batch. The route returns `{saved: n}`. It uses the existing `apiLimiter`. Server-only types are refused.
4. **Server-written events:**
   - `POST /api/designs` → `design_saved` (label = title).
   - `POST /auth/login`, wrong password or unknown email → `login_failed`. `userId` is set if the email exists. The label is a masked email: first letter, `***`, then `@domain`.
   - `POST /auth/forgot-password/request-otp`, after the code is sent → `password_reset_request`.
   - `deleteAccount()` → `account_deleted` with `{by, designs}` and no user ID, name or email. `deleteAccount` gains a `by` argument: `'self'` from `DELETE /auth/me`, `'admin'` from the admin route. The user's own events are deleted with the account, like their other data.
5. **Admin API:**
   - `GET /api/admin/app-activity/summary` returns:
     - `activeToday`, `active7`, `active30` (users with `lastActiveAt` in range) and `totalUsers`;
     - `dailyActive`: 30 entries of `{day, n}`, counted from distinct `userId` in `active` events by Malaysian day, with 0 for days without events;
     - `platforms`: share of users active in the last 30 days, by `lastPlatform`;
     - `versions`: Android versions with user counts, newest first;
     - `features`: 7-day counts for `ikea_tap`, `pdf_download`, share (the three types added together) and `paywall_open`;
     - `errors`: the 7-day count and the number of distinct users;
     - `security`: 7-day counts of `login_failed`, `password_reset_request` and `account_deleted`.
   - `GET /api/admin/app-activity` takes `group` (`feature`, `error`, `security`, `deleted`, or none for all), `platform`, `days` (1, 7, 30 or 90), `userId`, `page` and `limit`. It never returns `active` events, and it populates the user's name and email.
   - `GET /api/admin/users` gains a `lastActiveAt` sort key, and each row gains `lastActiveAt`, `lastPlatform` and `lastAppVersion`.
   - `GET /api/admin/users/:id` gains `recentActivity` (the last 10 events, without `active`) and `failedLogins30d`.
   - Export CSV gets a new kind, `app-events`.

## App (Flutter)

1. **`lib/services/event_log.dart`.** A small static queue: `EventLog.add(type, {label, designId})`.
   - It flushes every 10 seconds, at 10 queued events, and when the app goes to the background.
   - It is fire-and-forget and never throws. A failed send is dropped (*my call*: no retry storage).
   - It uses `AuthService` headers when signed in.
2. **Headers.** `authHeaders()` and the other request helpers add `X-App-Platform` (`web`, `android` or `ios`, from `kIsWeb` and the platform) and `X-App-Version`, from a new `const appVersion` that matches `pubspec.yaml`.
   - *My call:* the version is a hand-kept constant, not a new package. A test checks it against the version in `pubspec.yaml`.
3. **Call sites:**

   | Where | Event |
   |---|---|
   | Share sheet → Share image | `share_image` |
   | Share sheet → PDF plan | `share_pdf` |
   | Share sheet → As text | `share_text` |
   | PDF preview download or print (`pdf_preview_screen.dart`) | `pdf_download` |
   | IKEA link opened (`product_card.dart`, before `launchUrl`) | `ikea_tap`, label = product name |
   | `showPaywall()` | `paywall_open` |

   Each event carries the design title or ID where one is at hand.
4. **Errors.** In `main.dart`, `FlutterError.onError` and `PlatformDispatcher.instance.onError` call `EventLog.add('app_error', label: <message, first line, 200 chars>)`, and keep the current behaviour (`presentError` / debug print).
   - The same message is sent at most once a minute, and at most 20 errors per app session.
   - The error hook must never throw, or it would cause its own loop.
5. **Privacy Policy.** In `legal_content.dart`, "What We Collect" adds: *"app activity: which features you use (such as PDF downloads, shares and shop links), your device type and app version, and error reports. We keep it for 90 days to support and improve the app."* `legalLastUpdated` stays "December 2026". No new acceptance step.

## Admin console

1. **New section `appActivity`, label "App activity",** placed under Monitor right after Overview. It shows:
   - **Daily active chart (from B):** full width at the top, 30 bars, with "Today N · this week N · this month N of N users" under it. It reuses `widgets/charts.dart` if a bar chart is there; otherwise it uses simple bars.
   - **5 tiles (A):**
     - Active today;
     - Platform (web %, Android %, latest version);
     - Most used feature, with all four counts;
     - App errors in 7 days (users affected);
     - Sign-in problems in 7 days (wrong passwords, resets, accounts deleted).
   - **Filter chips:** All / Used a feature / Errors / Sign-in & security / Account deleted, plus a platform dropdown, a days dropdown (7 by default) and Export CSV.
   - **Feed table:**
     - columns: When (relative), User (name, or "(no account)" / "Deleted user"), What happened (a coloured kind tag and text), Details (label), and Platform (platform and version);
     - uses the existing `AdminTable` with paging;
     - clicking a row with a user opens that user in Users.
2. **Users:**
   - The table gains a sortable **Last active** column. Users with no activity for 14+ days get a muted "quiet" mark.
   - The side panel gains Last active, Platform · app version, Wrong passwords · 30 days, and **Recent activity** (10 rows). **See all activity →** opens App activity filtered to that user, with a chip that shows the filter and lets you clear it.
3. **Words:** the kind tags read "Feature", "Error", "Security" and "Account", as in the mockup. Their colours differ in lightness as well as hue.

## Delivery

Two PRs, one after the other:

- **PR 1: recording.** Backend model, headers, `authRequired` stamp, `POST /api/events`, server-written events, the app's `EventLog`, call sites, error hooks and Privacy text, with tests. Deploy the backend first, then web. The Android build follows the usual CI.
- **PR 2: console.** The admin APIs (summary, feed, user fields, CSV), the App activity page and the Users changes, with tests. Deploy the backend and the admin console.

## Testing

- **Backend tests:**
  - type allow-list and server-only refusal;
  - batch limits;
  - anonymous `app_error` only;
  - the 5-minute throttle and one `active` event per day (with mocked time);
  - `login_failed` masking;
  - `account_deleted` keeps no identity;
  - summary maths (daily buckets in Malaysian time, distinct users);
  - feed never returns `active`.
- **Flutter tests:**
  - `EventLog` never throws, batches, and drops on failure;
  - the error throttle;
  - `appVersion` matches pubspec;
  - each call site adds its event (widget tests with a fake sender);
  - App activity page and Users panel widget tests.
- **Live check after each deploy, with no AI tokens:**
  - a temp `@example.com` user drives the web app with Playwright: open a seeded design, share as text, open the PDF, tap an IKEA link and open the paywall;
  - a wrong password and a reset request;
  - then the console shows the events, tiles, chart and user panel;
  - delete the user after a pass and confirm an `account_deleted` row with no identity.
  - Evidence goes to forgeroom-testers `test-reports/fix-evidence/`.

## Left to the builder

- Exact Flutter file and widget split, reuse of `admin_widgets.dart` helpers, and chart drawing details.
- The masked-email helper's exact form, as long as the full address never appears.
- Index tuning beyond the three listed.
