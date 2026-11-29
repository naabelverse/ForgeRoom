# ForgeRoom Admin Panel — Design Spec

**Date:** 2026-11-29
**Status:** Draft, awaiting approval

## Why

ForgeRoom is a PSM (final-year project) app. The supervisor wants to see an
**admin module** during evaluation. The panel has to look complete and polished,
run against the real production backend and data, and be easy for the student
to explain in a viva. Today there is no admin concept at all: the JWT carries
only the user id, announcements are inserted by `backend/scripts/seedAnnouncements.js`,
feedback is only readable in Atlas, and nothing records AI/IKEA API usage.

## Goals

- A web admin panel at `https://admin.forgeroom.naabel.com`, built in Flutter
  from the same repo, sharing the app's theme and models.
- Every feature in the scope list below works end to end against the real API.
- Admin-only access, enforced on the server (not only hidden in the UI).
- Admin actions are recorded in an activity log.

## Non-goals

- Editing the style catalogue from the panel. Styles are hard-coded in
  `lib/utils/style_catalog.dart` and coupled to Explore photos in
  `lib/screens/explore_screen.dart`; making them dynamic means rewriting the
  mobile app.
- Replying to feedback (the app has no inbox to receive replies).
- Targeted announcements (they stay broadcast-only, as the app expects).
- Google sign-in on the admin panel (see Decisions).

## Anti-goals

- Breaking the mobile app. Every backend change must stay backward compatible
  with the deployed PWA.
- Any admin endpoint reachable by a non-admin token.
- Leaking secrets: the System page shows only whether a key is configured,
  never the value.

## Approaches considered

| Approach | Trade-off |
|---|---|
| **A. Flutter web, same repo, separate entry point (picked)** | One language and one look across the system; reuses `theme.dart`, models, `AuthService` patterns. Tables and charts take more hand work in Flutter. |
| B. Separate React + Vite app | Best component ecosystem for dashboards, but a second stack to defend in the viva and the look would need to be re-created by hand. |
| C. Server-rendered HTML from Express | Simplest deploy, but looks least like a "module" and is hard to make polished. |

The user picked **A**.

## Visual direction (decided)

The redesign row on the canvas https://claude.ai/artifact/YY8jTExoXph4brjrLDTGuC,
made with the impeccable (Operate mode), Emil Kowalski and taste-skill
guidance. It keeps B2's editorial look (picked earlier) and sets standard
working-screen structure underneath it:

- **Overview** = [R1](https://claude.ai/artifact/YY8jTExoXph4brjrLDTGuC#artboard-R1-Overview),
  plus the **Needs attention** list from
  [R2](https://claude.ai/artifact/YY8jTExoXph4brjrLDTGuC#artboard-R2-Attention)
  as a section of the Overview (alerts with Critical / Warning / Info chips,
  All / Feedback / System tabs, Dismiss + one action per item).
- **Every Manage screen** (Users, Designs, Announcements, Feedback) =
  [R3](https://claude.ai/artifact/YY8jTExoXph4brjrLDTGuC#artboard-R3-Users):
  a filterable, sortable table on the left (8/12 columns) and a detail panel
  on the right (4/12) for the selected row, with its actions.

The look itself:

- Linen & clay palette and fonts from `lib/utils/theme.dart`
  (Young Serif display, Albert Sans UI; `paper #F8F3EA` page,
  `chalk #EFE6D8` sidebar, `clay #A84E2A` primary, `ink #2B211A`).
  State colours sit on top only where they mean something: amber
  `#FBEBD3`/`#7A4E08` warning, red `#F6DCD8`/`#8F1C12` critical or
  suspended, olive `#E4E8D6`/`#3F4A26` OK.
- **Brand block** at the top of the sidebar: the ForgeRoom house mark (the
  app logo redrawn as a crisp line SVG: roof, lamp, armchair, plant) on a
  34 px espresso tile, then "ForgeRoom" in Young Serif with "ADMIN CONSOLE"
  under it in small spaced uppercase. No "Admin" pill. The same SVG is the
  favicon.
- **Sidebar** (~230 px, chalk, right border), grouped nav:
  - **Monitor:** Overview, API usage, System status
  - **Manage:** Users, Designs, Announcements, Feedback
  - **Security:** Activity log, Admins
  The active item is a clay-tint pill. Count badges show open items (e.g.
  Feedback 3, API usage "!"). The admin's name and Sign out sit at the bottom.
- **Page header:** a small uppercase eyebrow (date or section), a serif page
  title (a plain name like "Overview", not a headline sentence), and controls
  on the right: a 7 / 30 / 90-day segmented control and the primary action as
  a clay pill.
- **Alert banner** under the header when something needs action (e.g. IKEA
  quota ≥ 80%, key expiry ≤ 60 days).
- **KPIs** as a ruled strip (dark top rule, thin dividers), not cards. Each
  shows its value, a sparkline of recent history, and a delta coloured by
  direction.
- **Signature move: palette strips.** Each design's real `colorPalette` is
  drawn as a 5-chip strip wherever a design appears (tables, user detail,
  galleries).
- **Charts:** designs per day stacked as renders vs text-only; rating
  distribution bars.
- **Tables:** sortable column headers, tabular numbers, row hover tint, and
  the selected row tinted with a clay left edge.
- **Dark espresso card** for the API budget.
- **Motion** (Emil Kowalski): buttons scale to 0.97 on press (160 ms,
  `cubic-bezier(.23,1,.32,1)`); hover effects only on fine pointers; no
  animation on frequently repeated actions; nothing longer than 300 ms
  except dialogs.
- Touch targets ≥ 44 px for primary controls; no violet anywhere.
- UI copy in English, matching the mobile app.

## Scope — features

### 1. Admin sign-in
- Email + password via the existing `POST /api/auth/login`. The panel rejects
  the session client-side if `user.role !== 'admin'`, and the server rejects
  every `/api/admin/*` call from non-admins.
- First admin is created with `backend/scripts/makeAdmin.js <email>` (sets
  `role: 'admin'` on an existing user). Further admins are promoted from the
  Admins page.

### 2. Dashboard
- KPI strip: total users, new users this week, designs generated (+ this week),
  average rating (+ count), active announcements.
- Needs attention list (see Visual direction).
- Latest designs table: palette strip, room, style, user, render status, time.
- "What people say": average rating and 2 latest comments.
- API budget card (this month's Claude calls, OpenAI renders, IKEA quota used of
  250, estimated cost, Anthropic key expiry 31 Jan 2027).
- Charts: new users and designs per day (last 30 days), rating distribution 1–5,
  top 5 styles and top 5 room types.

### 3. Users
- Paginated table: name, email, sign-in method (Google if `googleId`, else
  Email), design count, joined date, role, status.
- Search by name/email; filter by sign-in method and status.
- Detail page: profile, their designs, their feedback.
- Actions: suspend / reactivate, delete (cascades to their designs, images and
  feedback), promote / demote admin.

### 4. Designs
- Grid of all designs, filter by style, room type and date range, paginated.
- Detail view: render, room photo, analysis, layout recommendations, colour
  palette, decoration ideas, furniture list, owner.
- Delete (also deletes the stored `Image` rows its URLs point at).

### 5. Announcements
- List of all announcements including inactive ones.
- Create, edit, toggle active, delete. Fields: type
  (`recommendation` | `app_update`), title, body.
- Replaces the seed script as the way to publish them; the mobile app keeps
  reading `GET /api/announcements` unchanged.

### 6. Feedback
- Paginated list of rating + comment + user + date, filter by star rating,
  average and distribution at the top.

### 7. API usage & cost
- New `ApiUsage` log written by `backend/routes/ai.js` for every call to
  `/vlm`, `/llm`, `/image` and `/ikea`.
- Page shows, for a chosen month: calls per kind, success vs error rate,
  average latency, estimated cost, IKEA upstream hits vs 250 quota (cache hits
  counted separately), and a recent-calls table.

### 8. System status
- Database connection state, server uptime, backend version (package.json).
- Configured yes/no for `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`,
  `RAPID_API_KEY`, `RESEND_API_KEY`, `GOOGLE_CLIENT_ID`.
- Warning banner counting down to the Anthropic key expiry (2027-01-31).
- Collection counts (users, designs, images, feedback, announcements, IKEA cache).

### 9. Activity log
- Every admin write action recorded: who, action, target, short summary, time.
- Paginated list, filter by admin and action.

### 10. Admins
- List of admins; promote a user by email; demote an admin.

### 11. CSV export
- Users, designs and feedback, from their pages (and Dashboard's "Export").

## Backend changes

### Model changes
- `User`: add `role: { enum: ['user','admin'], default: 'user' }` and
  `status: { enum: ['active','suspended'], default: 'active' }`. Existing
  documents need no migration (defaults apply on read). `toJSON` keeps
  exposing both — the mobile app ignores unknown fields.
- New `ApiUsage`: `kind` (`vlm|llm|image|ikea`), `userId`, `ok` (bool),
  `status` (HTTP code), `ms` (latency), `cached` (ikea only),
  `inputTokens`/`outputTokens` (Claude only, from `msg.usage`), `backfilled` (bool), `designId` (backfill only), `createdAt`.
  Index on `createdAt`. Logging is fire-and-forget: a failed write never fails
  the user's request.
- New `AuditLog`: `adminId`, `action` (e.g. `user.suspend`,
  `announcement.create`), `targetType`, `targetId`, `summary`, `createdAt`.

### Auth
- `adminRequired` middleware: verifies the JWT, loads the user, requires
  `role === 'admin'` and `status === 'active'`. Role lives in the DB, not the
  token, so a demotion takes effect on the next request.
- Suspension: `login` and `google` return `403 { error: 'Account suspended' }`
  for suspended users; `authRequired` also rejects suspended users with 403 so
  existing sessions stop working. This adds a `User.findById` to
  `authRequired`; the existing tests in `backend/test/api.test.js` run without
  Mongo and must stub it.

### Routes — `backend/routes/admin.js`, mounted at `/api/admin` behind `adminRequired`
- `GET  /stats` — dashboard numbers and series.
- `GET  /users?q=&provider=&status=&role=&page=&limit=`
- `GET  /users/:id` — user + designs + feedback.
- `PATCH /users/:id` — `{ status }` and/or `{ role }`.
- `DELETE /users/:id` — cascade delete.
- `GET  /designs?style=&roomType=&from=&to=&page=&limit=`
- `GET  /designs/:id`, `DELETE /designs/:id`
- `GET  /announcements`, `POST /announcements`, `PATCH /announcements/:id`,
  `DELETE /announcements/:id`
- `GET  /feedback?rating=&page=&limit=`
- `GET  /usage?month=YYYY-MM`
- `GET  /system`
- `GET  /audit?adminId=&action=&page=&limit=`
- `GET  /export/:kind` — `users|designs|feedback`, `text/csv`.

List endpoints return `{ items, total, page, limit }`.

### Safety rules (server-enforced)
- An admin cannot suspend, delete or demote themselves.
- The last active admin cannot be demoted, suspended or deleted.
- All write routes validate their input and write an `AuditLog` row.

## Frontend

- Entry point `lib/admin_main.dart`; admin code under `lib/admin/`
  (screens, a sidebar shell, an `AdminApi` service). Reuses `theme.dart`,
  `lib/models/`, and the token storage pattern from `AuthService`, under a
  separate storage key so an admin session never collides with an app session
  in the same browser.
- Navigation: a sidebar shell holding the selected section; no router package.
- Charts drawn with plain widgets (bars from `Container`s, as in the mockups);
  no new chart dependency.
- Responsive enough to demo on a laptop; the sidebar collapses to a drawer
  below ~900 px.
- Destructive actions (delete, suspend, demote) open a confirmation dialog.
- Empty, loading and error states on every list.

## Deploy

- Build: `flutter build web --release -t lib/admin_main.dart
  --dart-define=API_BASE_URL=https://api.forgeroom.naabel.com
  --output build/admin_deploy`.
- New Railway service `admin` in the `forgeroom` project, served by the same
  `web/Caddyfile`; custom domain `admin.forgeroom.naabel.com` (DNS in Railway).
- Backend redeployed with the new routes. The mobile PWA needs no redeploy
  unless the builder adds a suspended-account message there.

## Testing

- Backend (`node --test`): non-admin token gets 403 on `/api/admin/*`;
  self-protection and last-admin rules; suspended user gets 403 on login and
  on an authed route; usage logging does not break `/api/ai/*` when its write
  fails.
- Flutter: one widget test that the admin shell renders and rejects a
  non-admin user.
- Manual: walk every page against production with a real admin account before
  the evaluation.

## Decisions made on the user's behalf (Claude's calls)

- Admin sign-in is email + password only; Google sign-in would need the admin
  origin added to the OAuth client for little demo value.
- Cost is an estimate from flat per-call figures measured in production
  (~$0.035 per design analysis + plan, ~$0.045 per render), labelled
  "estimated" in the UI.
- No chart package; hand-drawn bars.
- Separate subdomain rather than a `/admin` path on the app's domain.

## Settled details (from the builder review)

- **Counts source.** Dashboard design/user KPIs and series count live
  `Design`/`User` documents (deleted ones drop out). `ApiUsage` is only for
  the API usage page and cost; the two are not reconciled, and the API page
  says so in a caption.
- **Cascades.** Image URLs are `<api>/api/images/<id>` (`routes/images.js`).
  Deleting a design parses the id from `generatedImageUrl` and `roomPhotoUrl`
  when they match that pattern and deletes those `Image` rows; other URLs are
  ignored. Deleting a user deletes all their `Design`, `Image` (by `userId`)
  and `Feedback` rows and `Otp` rows for their email. Best-effort sequential
  deletes, no transaction; the user row is deleted last.
- **Suspension check.** `authRequired` does one `User.findById` per request
  (indexed, negligible next to multi-second AI calls), no cache, so suspension
  is immediate. It sets `req.user` as well as `req.userId`.
- **Tokens.** Admin panel reuses the existing login and 14-day token; role is
  re-checked from the DB on every admin request. CORS stays open.
- **Cost.** Flat per call: `vlm` $0.0175, `llm` $0.0175 (together the measured
  ~$0.035 per design), `image` $0.045, `ikea` $0. Constants in one place in
  `routes/admin.js`. Token counts are stored and shown as totals, not priced.
- **Definitions.** "Active admin" = `role: 'admin'` and `status: 'active'`.
  `ApiUsage.ok` = upstream returned 2xx; IKEA cache hits are `ok: true,
  cached: true` and don't count toward the 250 quota.
- **Usage backfill (user's choice).** `backend/scripts/backfillUsage.js`
  runs once after deploy: for each existing `Design`, it writes one `vlm` and
  one `llm` `ApiUsage` row at the design's `createdAt`, plus one `image` row
  when the design has a `generatedImageUrl` pointing at a stored `Image`. Rows
  carry `backfilled: true`, `ok: true`, no latency or tokens. The script is
  idempotent (it skips designs already backfilled, keyed by `designId` on the
  row). The API usage page labels backfilled rows "estimated (backfilled)"
  and leaves them out of the latency and error-rate figures. IKEA history
  can't be estimated, so quota tracking starts on deploy day, and the page
  says so.
- **Needs attention.** Computed by `GET /stats`. The sources are feedback
  rated ≤ 2★ that hasn't been reviewed yet, renders that failed in the last
  24 h (from `ApiUsage`), IKEA quota ≥ 80%, and Anthropic key expiry ≤ 60
  days. "Dismiss" on a feedback item sets a new `reviewedAt` field on
  `Feedback`, through `PATCH /feedback/:id`, and writes an audit row. System
  alerts can't be dismissed; they clear on their own when the condition ends.
- **Key expiry.** `ANTHROPIC_KEY_EXPIRES = '2027-01-31'` constant; after that
  date the banner says "expired".

## Left to the builder

- Exact widget breakdown and file split under `lib/admin/`.
- How CSV downloads are triggered in the browser.
- Page sizes, debounce on search, date formats.
- Whether the mobile app shows a dedicated "account suspended" message or just
  the server's error text on login.
