# ForgeRoom Pro (Subscription) — Design Spec

**Date:** 2026-12-02
**Status:** Draft, awaiting approval

## Why

ForgeRoom is a PSM (final-year project) app. The student wants to show the
evaluators a complete, working subscription flow: free users hit a limit, pay,
and continue. It runs against the real backend in **Bayarcash sandbox (test
mode)**. Real payments are a bonus for later: the student is applying for a
Bayarcash merchant account now, and going live must be only a matter of
changing environment variables, not code.

Each design also costs real money (about $0.08: Claude ~$0.035 plus the OpenAI
render ~$0.045). Both providers are prepaid $5 with auto-reload off, so the
limits protect that budget too.

## Rules (decided with the student)

| | Free | Pro |
|---|---|---|
| Designs | **2 per calendar month** | **25 per 30-day pass** |
| Resets | 00:00 on the 1st, Asia/Kuala_Lumpur | when the pass ends |
| Price | — | **RM9.90 per 30 days**, one FPX payment |
| Renewal | — | none (no auto-renew). The user buys a new pass when the current one ends or is used up |

- **What counts as one design:** a run of the pipeline in which the Claude
  design-plan step (`/api/ai/llm`) succeeds. If the AI fails before the plan
  is done (VLM error, LLM error, refusal, timeout), the design is not counted.
  If only the render fails, it still counts, because the user still gets a
  design.
- **Demo/mock mode does not count.** When the AI key is missing, `/llm` returns
  503 and the client falls back to mock data. That run is released.
- **Existing users** start at zero on launch day. Usage before launch is not
  counted (counting only uses the new `Generation` records).
- **Admins** are never blocked. Their runs are still recorded.
- **Buy any time, leftover designs carry over** *(student's decision)*:
  - A Pro user can buy a new pass at any moment.
  - The new pass starts **now** with a full 30 days. The current pass ends at
    that moment.
  - The designs left in the old pass are added to the new one:
    quota = 25 + `carryOver`. Example: 3 designs and 10 days left, then buy →
    28 designs for 30 days from today.
  - The user never loses anything: the leftover designs move over, and the
    remaining days are replaced by a longer 30 days.
  - There is no stacking, no "already Pro" block, and no special race case.
    Two payments landing together just start a pass each, the second carrying
    over the first one's 25.
  - Pro users always see "Add 30 days" (Profile, and the paywall at 0).
- **When Pro ends**, the user goes back to free, with 2 for the current
  calendar month. *(My call:)* only designs made **on the free plan** count
  toward the free 2 (the quota query filters `Generation.plan = 'free'`), so
  designs made during Pro earlier in the month do not use up the free quota.

## Goals

- The limit is enforced **on the server**. A client that skips the app's
  checks, or calls `/api/ai/*` directly, cannot get more AI work than its quota.
- A full payment flow in Bayarcash sandbox: Subscribe → Bayarcash FPX page →
  pay with a sandbox bank → back in the app as Pro.
- The payment is confirmed only by Bayarcash's signed server-to-server
  callback, never by the browser return alone.
- The admin panel shows each user's plan and all payments. An admin can grant
  or end Pro by hand (the demo fallback if the gateway misbehaves on the day).
- Going live means changing env vars only.

## Non-goals

- Auto-renew (FPX Direct Debit). Planned as a later addition (see "Later:
  Direct Debit"). The data model must not block it.
- Refunds, coupons, multiple plans, annual pricing, proration.
- Our own invoices or receipts. Bayarcash sends the payer its receipt.
- Card, e-wallet or DuitNow channels. FPX only (`payment_channel = 1`).
- Expiry reminders (push or email). The profile simply shows the end date.

## Anti-goals

- A user paying and not getting Pro. The callback must be idempotent and
  must survive retries. The admin "Grant Pro" path is the manual fix.
- Getting Pro without paying: a forged callback, a forged return URL, an
  amount mismatch, or replaying someone else's order number.
- Bayarcash secrets in the client. The root `.env` is a public asset on web,
  so all Bayarcash calls happen in the backend.
- A user who already hit the limit being charged AI cost anyway: the server
  rejects before any upstream call.

## Approaches considered

1. **Stripe Checkout + Subscriptions (test mode).** A true auto-renewing
   subscription with a hosted portal. Rejected: the student is applying for
   Bayarcash, a Stripe live account in Malaysia probably needs SSM
   registration, and Stripe subscriptions are card-only (no FPX recurring).
2. **Bayarcash FPX Direct Debit.** A true auto-renew through an FPX
   mandate. Deferred: mandate enrolment adds states (pending, approved,
   deductions, termination), its API documentation is thin, and it adds risk
   on demo day.
3. **Bayarcash one-off FPX payment = "Pro 30 days" pass.** *Chosen.* It is
   the simplest flow that is fully documented (payment intent plus a signed
   callback), evaluators see a real FPX bank page, and it goes live with the
   same code. Pro is stored as dated passes, so Direct Debit later only adds
   another way to create a pass.

A fourth option, a fake in-app payment with no gateway, was dropped because an
evaluator can tell it is not real.

## How it works

### 1. Generation ticket (server-side enforcement)

Today the client drives one design through four separate calls
(`lib/providers/design_flow_provider.dart` `runDesignPipeline`):
`/api/ai/vlm` (only with a photo) → `/api/ai/llm` → `/api/ai/ikea` (up to 4
keywords) → `/api/ai/image`. The server cannot tell which calls belong to one
design, so a counter on any one endpoint is bypassable.

New flow:

1. The client first calls **`POST /api/ai/generations`**. The server works
   out the user's plan and window, counts what has been used, and either:
   - returns `201 { generationId, billing }` and creates a `Generation` with
     status `reserved`, or
   - returns `402 { error, code: 'quota_exceeded', billing }`.
2. Every `/api/ai/vlm|llm|ikea|image` call must carry the header
   **`X-Generation-Id`**. Middleware loads the Generation and rejects the call
   (`403`, `code: 'generation_invalid'`) if any of these hold:
   - it belongs to another user,
   - its status is `released`,
   - it is older than **15 minutes** (a real run takes about 60s),
   - that step is already used up. Limits per Generation: `vlm` 1, `llm` 1,
     `image` 1, `ikea` 4 (the client's existing 4-keyword cap). IKEA cache
     hits count toward the 4 too.
   The step counter is incremented **atomically before** the upstream call
   (`findOneAndUpdate` with a `steps.<kind> < limit` condition), so parallel
   requests cannot overshoot.
   **Step order is enforced too:**
   - `vlm` is only allowed while the Generation is `reserved` and `llm` is
     still 0.
   - `ikea` and `image` are only allowed once the Generation is `counted`.
   So nobody can get IKEA searches (shared 250/month quota) or renders without
   a design plan being counted first. (The client already calls them in this
   order, `design_flow_provider.dart:153-221`.)
3. When `/llm` finishes:
   - On a 2xx answer that is not a refusal, the status becomes `counted`,
     but only if `stop_reason` is `end_turn` and the reply text contains a
     JSON object that parses (the same extraction `LlmService._parseJsonDraft`
     does on the client). Otherwise the user gets an error and no design, so
     the run is `released` *(my call)*.
   - On an error, a refusal, or 503 (not configured), the status becomes
     `released`.
   When `/vlm` finishes:
   - 2xx → set `vlmOk: true`.
   - Error or refusal → `released` (the client stops the run there).
   - **503 (not configured) leaves it `reserved`.** The client then uses its
     mock analysis and still calls `/llm`, and releasing here would turn demo
     mode into a 403.
4. **Usage in a window** = Generations in that window with status `counted`,
   plus `reserved` ones younger than 15 minutes (in-flight runs hold their
   slot), plus `reserved` ones older than 15 minutes with `vlmOk: true`
   (`steps.vlm` is not enough: it is incremented before the call, so it is
   also set when the call failed). The last group closes a loophole: without it,
   someone could call `/vlm` (a paid Claude call) and stop before `/llm`,
   forever, without using quota. An **abandoned** run that never made a paid
   call gives its slot back. A run that **failed** upstream is `released`
   explicitly and never counts.
5. **Concurrency:** two `POST /generations` calls at the same moment must not
   both take the last slot. The builder picks the mechanism. Options are a
   MongoDB transaction (Atlas M0 is a replica set, so transactions work) or a
   per-user conditional update on a counter field.

A missing or malformed id (not a valid ObjectId) is also a 403, not a 500
from a Mongoose cast error. The `cors()` default reflects the requested
headers, so the custom header passes the browser preflight from
forgeroom.naabel.com to api.forgeroom.naabel.com. Verify that once in the
browser.

**Demo mode side effect:** with no Anthropic key, `/llm` 503 releases the
run, so the client's later `/ikea` and `/image` calls get 403. IKEA then falls
back to search links and the render to the placeholder. This only affects a
backend with no AI key (never production), and is accepted.

Old cached PWA bundles do not send `X-Generation-Id`, so their AI calls get
403 until the app reloads. This break is deliberate (otherwise the limit is
bypassable). The client's error message tells the user to reopen the app.

### 2. Plan and window

- **Pass** = a `Payment` with status `paid` that has `periodStart` and
  `periodEnd`. Creating a pass (callback success or admin grant):
  - no active pass → `carryOver = 0`;
  - active pass → `carryOver` = its remaining designs (its quota minus its
    counted and in-flight runs), then set that pass's `periodEnd = now`.
  Then `periodStart = now`, `periodEnd = now + 30 days`, and
  `user.proUntil = periodEnd`. Do this in one transaction (or one per-user
  lock), so two simultaneous callbacks can't both read the same leftover. The
  same rules apply to an admin grant.
- **Pro now** = a paid pass with `periodStart <= now < periodEnd` exists.
  Window = that pass's `[periodStart, periodEnd)`, quota `25 + carryOver`. Only Generations
  with `plan = 'pro'` count.
- **Free** = no active pass. Window = the current KL calendar month (reuse
  `klMonth()` and `monthRange()` from `backend/utils/admin.js`), quota 2. Only
  Generations with `plan = 'free'` count.
- `Generation.plan` is set at `POST /generations` from the plan at that
  moment (`free`, `pro` or `admin`). Admin rows never count toward anything,
  even if the account is later demoted.
- **Admin** = role `admin`. Quota is unlimited, `remaining` is `null`.

`billing` object (returned by `/api/billing/me`, `POST /api/ai/generations`,
and the 402):

```json
{
  "plan": "free" | "pro" | "admin",
  "quota": 2,
  "used": 1,
  "remaining": 1,
  "resetsAt": "2027-01-01T00:00:00+08:00",
  "proUntil": null,
  "price": "9.90",
  "paymentsEnabled": true,
  "canBuy": true,
  "lastPayment": { "orderNumber": "FR…", "status": "pending", "createdAt": "…" }
}
```

`canBuy` = `paymentsEnabled` (kept as its own field, so a future rule needs
no app change). The app shows the buy button only when it is true. `lastPayment` is the
user's most recent FPX Payment, or `null`. The app uses it to finish the
pending-checkout check (F3–F5).

`resetsAt` is the next 1st of the month for free and `periodEnd` for Pro.
`proUntil` is the end of the current pass. `paymentsEnabled` is false when
the Bayarcash env vars are missing.

### 3. Payment flow (Bayarcash, API v3)

The Bayarcash details below come from the official Go and PHP SDK source, not
from the API reference. The builder must confirm the request body encoding
and the response field names with one sandbox call before building on them.

- Base URL: sandbox `https://api.console.bayarcash-sandbox.com/v3/`, live
  `https://api.console.bayar.cash/v3/`, chosen by `BAYARCASH_ENV`.
- Auth: `Authorization: Bearer <BAYARCASH_API_TOKEN>`. The secret key is only
  used for checksums.

**Checkout: `POST /api/billing/checkout`** (auth required, at most **5 per
user per hour**, like `/api/support`, so repeated taps can't flood Bayarcash
with intents)

1. If payments are not configured → 503.
2. Create a `Payment` with status `pending`, amount `"9.90"` (server constant,
   never from the client), and `orderNumber = "FR" + payment._id` (26 chars,
   within Bayarcash's 30-char limit).
3. `POST {base}payment-intents` with `portal_key`, `order_number`, `amount`,
   `payer_name`, `payer_email`, `payment_channel=1`, `callback_url` and
   `return_url`, plus `checksum`. The checksum is HMAC-SHA256 (secret key,
   lowercase hex) over the values sorted by key
   (`amount|order_number|payer_email|payer_name|payment_channel`). Send
   `Idempotency-Key: <orderNumber>`.
4. Store the intent id and reply `{ url }`. The client opens it as described
   under Return below.

The carry-over is computed when the payment is confirmed (callback), not at
checkout, so designs used while the bank page is open are accounted for.

The payer name is the account name, trimmed to 150 characters. If it is empty,
the email is used.

**Callback: `POST /api/billing/callback`** (public, `application/x-www-form-urlencoded`)

1. Verify the checksum. Take these fields, sorted by key, with a missing field
   as `""`: `amount, currency, datetime, exchange_reference_number,
   exchange_transaction_id, order_number, payer_bank_name, payer_email,
   payer_name, record_type, status, status_description, transaction_id`.
   Join them with `|`, HMAC-SHA256 with the secret key, and compare in constant
   time. A bad checksum → 400 and the attempt is logged.
2. Find the `Payment` by `order_number`. If there is none → 404. Compare the
   `amount` **as integer cents** (`"9.9"` and `"9.90"` are equal). If it
   differs → mark the Payment `failed`, log it, and return 400.
3. `status == 3` (success) and the Payment is not already `paid` (that is,
   `pending`, `failed` or `cancelled`: a late success after a failure callback
   still means money was taken) → set it to `paid`, store `transactionId`,
   `exchangeReference` and `payerBankName`, and create the pass (section 2).
   Do this as one conditional update (`status: {$ne: 'paid'}` → `'paid'`), so
   a retried callback does nothing. If the user has since deleted the account
   (`userId` unset), mark it `paid`, log it, and create no pass.
4. `status` 2 / 4 / 5 (failed / cancelled / abandoned) → `failed` or
   `cancelled`. `0` / `1` (new / pending) → leave it unchanged.
5. Always reply 200 to a callback that passed verification, including
   duplicates, so Bayarcash stops retrying.

**Return: `GET` and `POST /api/billing/return`** (public, a browser redirect.
v3 sends query parameters with GET, v2 sends a form POST. Accept both, so the
code doesn't depend on the API version)

- Verify that return's checksum. Its fields, sorted by key: `amount, currency,
  exchange_reference_number, exchange_transaction_id, order_number,
  payer_bank_name, status, status_description, transaction_id`.
- **Never grant Pro here.**
- **The demo runs on the PWA installed on a phone (student's answer).** In an
  installed PWA, the bank page may open in a separate browser context
  (Android Custom Tab, iOS Safari) that doesn't have the app's login token. So
  the return does **not** depend on a session. It serves a small
  self-contained HTML page, styled like the app (linen background, serif
  heading), that says "Payment successful" / "Payment failed or cancelled" /
  "Payment is processing". It has an "Open ForgeRoom" link to
  `${APP_URL}/?payment=<status>` and a line saying "You can close this page
  and go back to the app."
- **The app learns the result by itself:**
  - Whenever a checkout was started (remembered in `shared_preferences` as
    the pending order) and the app comes back to the foreground (Flutter
    `AppLifecycleState.resumed`, which also fires on web `visibilitychange`),
    it refreshes `/api/billing/me`, polling every 3s for up to 30s.
  - When Pro shows up, it shows "You're on Pro until …" and forgets the
    pending order.
  - The `?payment=` query does the same when the app is opened from the link.
- The checkout URL is opened with `url_launcher` in the default mode (not
  `_self`), so the PWA itself stays open behind the bank page.
- If the callback never arrives (for example because the sandbox misbehaves),
  the admin can grant Pro by hand. Optionally, the builder may also re-check a
  pending Payment with `GET {base}transactions?order_number=` when the user
  opens billing.

`server.js` must parse urlencoded bodies for `/api/billing/callback`. The
callback and return routes stay outside `authRequired`.

### 4. Data model

**New `Generation`** (`backend/models/Generation.js`):
`userId` (indexed), `status: reserved|counted|released`,
`steps: { vlm, llm, ikea, image }` (numbers, default 0), `vlmOk` (boolean),
`plan: free|pro|admin` (the plan at start; used for counting, see section 2),
timestamps. Index `{ userId: 1, createdAt: -1 }`.

**New `Payment`** (`backend/models/Payment.js`):
`userId`, `orderNumber` (unique), `amount` (string, `"9.90"`, or `"0.00"` for
an admin grant), `status: pending|paid|failed|cancelled`,
`source: fpx|admin` (later: `direct_debit`), `intentId`, `transactionId`,
`exchangeReference`, `payerBankName`, `periodStart`, `periodEnd`,
`carryOver` (number, default 0: designs brought over from the previous pass),
`grantedBy` (admin user id, admin grants only), timestamps. Admin grants
also need a unique `orderNumber`: `"AD" + payment._id`. A `pending` Payment
older than 1 hour is shown in the admin as "Abandoned" (display only, the
stored status stays `pending`, so a late success callback still works).

**`User`** gains `proUntil: Date | null`. It is a cache of the latest
`periodEnd`, so the user list can show the plan without a join.

**Account deletion** (`backend/utils/deleteAccount.js`): delete the user's
Generations. Keep their Payments as financial records, but unset `userId`, the
same way `ApiUsage` rows are kept today.

### 5. Flutter app

The app UI copy is English, matching the rest of the app.

- **New `BillingService`** (`lib/services/billing_service.dart`):
  `me()`, `startGeneration()` (returns the id, or throws a
  `QuotaExceeded(billing)`), `checkout()` (returns the URL).
- **Pipeline:** `runDesignPipeline` first calls `startGeneration()`. On
  `QuotaExceeded` it sets a new stage, `DesignFlowStage.quotaExceeded`, instead
  of `error`. It passes the id to `VlmService`, `LlmService`,
  `FurnitureApiService` and `ImageGenService`, which add `X-Generation-Id` to
  their headers. A cleaner alternative the builder may choose: let
  `AuthService.authHeaders()` take an optional generation id.
- **Input screen:** under the Generate button, a single line:
  - Free: "1 of 2 free designs left this month"
  - Pro: "18 of 25 designs left · Pro until 2 Jan"
  - At zero: the line reads "No free designs left. Resets 1 Jan", and
    pressing Generate opens the paywall instead of navigating to Loading.
  - The quota check happens again on the server. The screen only pre-empts it.
  - If billing failed to load (offline, server error), the line is hidden
    and Generate stays enabled. The server decides.
- **Paywall bottom sheet:**
  ```
  ┌──────────────────────────────┐
  │  You've used your 2 free     │
  │  designs this month          │
  │                              │
  │  ForgeRoom Pro               │
  │  RM9.90 / 30 days            │
  │  · 25 designs                │
  │  · Pay once with FPX,        │
  │    no auto-renew             │
  │                              │
  │  [ Pay with FPX ]            │
  │  Maybe later                 │
  │  Free designs reset 1 Jan    │
  └──────────────────────────────┘
  ```
  "Pay with FPX" calls `checkout()` and opens the URL (see section 3,
  Return). If `paymentsEnabled` is false, the button is replaced by the note
  "Pro is coming soon". This covers both "not configured" and "sandbox, and
  this account is not on the test list".
- **Return handling:** described in section 3 (refresh on resume while a
  checkout is pending, plus the `?payment=` query). The snackbar reads
  "You're on Pro until …" or "Payment failed or was cancelled", and the query
  is cleared from the address bar afterwards.
- **Profile:** a new "Plan" section with the plan name, usage ("1 of 2 used
  this month"), the Pro end date, and a button that opens the paywall:
  - "Upgrade to Pro" on free;
  - "Add 30 days" on Pro, with the hint "Starts today · your N designs left
    carry over".
  It also lists the last 5 payments (date, amount, status). Dates are shown in
  the device's local time.
- **Loading screen:** if the stage becomes `quotaExceeded` (a race with
  another device), pop back to Input and open the paywall.
- **Freshness:** billing is fetched when the Input screen opens, after every
  finished or failed run, and after sign-in. On sign-out it is cleared with
  the rest of the user's state.
- **Legal text** (`lib/widgets/legal_content.dart`, bump `legalLastUpdated`):
  - **Terms** gains a "ForgeRoom Pro" section: the price and what it gives,
    that it is a one-off 30-day pass with no auto-renew, that free designs
    reset monthly, and a refund policy. *(My call:)* "No refunds for used
    passes. Contact support@naabel.com within 7 days if a payment did not
    activate Pro."
  - **Privacy** names Bayarcash as the payment processor, and states that
    payment records are kept after account deletion (unlinked from the user).
    Without that, today's text ("delete your account together with all its
    designs…") would be wrong.
  - Payment gateways usually review the merchant's website for pricing, terms
    and a refund policy when they approve a merchant account. This is general
    practice, not confirmed for Bayarcash. Check that these pages are
    reachable **without signing in** from forgeroom.naabel.com, and add a
    public route if they are not.

### 6. Admin panel

- **Users table:** a new "Plan" column (Free / Pro until date / Admin).
- **User detail:** "Grant 30 days Pro" (creates an admin-source pass, amount
  `0.00`, following the pass rules in section 2) and "End Pro":
  - passes with `periodEnd > now` get `periodEnd = now`;
  - passes not yet started get `periodStart = periodEnd = now`;
  - `proUntil = now`. Both are written to the audit log
  (`user.grant_pro` / `user.end_pro`). The user detail also lists the user's
  payments and this window's usage.
- **New Payments page:** a table of all payments (date, user, amount, status,
  source, bank, order number), filtered by status, plus a headline of paid
  revenue this KL month.
- **Overview:** one more stat card, "Pro users" (active passes now).

Endpoints: `GET /api/admin/payments`, `POST /api/admin/users/:id/pro`,
`DELETE /api/admin/users/:id/pro`. The `GET /users` response gains `proUntil`.

### 7. Configuration

Backend env (Railway `backend` service, and `backend/.env` locally):

```
BAYARCASH_ENV=sandbox            # or production
BAYARCASH_API_TOKEN=...          # personal access token
BAYARCASH_SECRET_KEY=...         # checksum key
BAYARCASH_PORTAL_KEY=...
APP_URL=https://forgeroom.naabel.com
API_URL=https://api.forgeroom.naabel.com   # builds callback_url / return_url
BAYARCASH_TEST_EMAILS=a@x.com,b@y.com    # sandbox only: who may check out
```

When any of the first four is missing, `paymentsEnabled` is false, and the
quota is still enforced. The admin System page shows "Bayarcash: sandbox /
production / not configured", never a key value.

**Sandbox allowlist (student's decision).** The backend runs in sandbox on the
live site, and a sandbox payment costs nothing, so without a gate anyone could
take free Pro passes and burn the prepaid AI credit (~$2 per pass). While
`BAYARCASH_ENV=sandbox`:
- only accounts whose email is in `BAYARCASH_TEST_EMAILS` (comma-separated,
  case-insensitive) may check out;
- for every other account, `paymentsEnabled` is `false`, and
  `POST /api/billing/checkout` returns 403;
- the free limit still applies to everyone.

In `production` the list is ignored.

Going live: set `BAYARCASH_ENV=production` and swap in the three live keys.
No code change.

## Build order (student's decision: no sandbox keys yet)

The Bayarcash merchant application is still pending, so there are no sandbox
credentials yet. Build in two phases, so nothing waits on the keys:

1. **Phase 1, works without Bayarcash:** the `Generation` ticket and quota on
   all four AI routes, `Payment` passes, `/api/billing/me`, the input-screen
   quota line, the paywall (showing "Pro is coming soon"), the Profile Plan
   section, the admin Plan column, Grant/End Pro and Payments page, and the
   legal text (Terms, Privacy, refund policy). The legal text goes in this
   phase because the Bayarcash application may want to see it now. Phase 1 is
   demoable end to end with admin-granted Pro. Ship it.
2. **Phase 2, when the sandbox keys arrive:** checkout, callback, return
   page, and the allowlist. First make one real sandbox call to confirm the
   body encoding and response keys. Then test the callback against the
   deployed backend, since Bayarcash cannot reach localhost.

### 8. Tests

Backend (`node --test`, extending `backend/test/api.test.js`):
- Checksum: sign/verify against a fixed vector, and reject a tampered field.
- Quota: free window rolls over at KL midnight on the 1st. A Pro window uses
  the pass dates. A new pass when the current one is used up starts now and
  ends the old one, with quota 25 + leftover. Two simultaneous success
  callbacks carry over correctly (no double-counted leftover). Pro designs don't use up the free 2 after Pro ends. An expired
  reservation without `vlmOk` frees its slot. A released run does not count.
  A `/vlm` 503 leaves the run usable for `/llm`.
- Ticket: a missing or foreign id → 403. A second `/llm` on the same id → 403.
  A fifth `/ikea` → 403. `/image` or `/ikea` before `/llm` is counted → 403.
  `/vlm` after `/llm` → 403. A reservation abandoned after a successful
  `/vlm` still counts once it is 15 minutes old.
- Callback amount `"9.9"` matches the stored `"9.90"`. A success callback
  after a failure callback still activates Pro, exactly once.
- Concurrency: two parallel `POST /generations` with 1 slot left → exactly one
  201.
- Callback: success creates exactly one pass even when posted twice. An amount
  mismatch, a bad checksum, or an unknown order is rejected. Return never
  grants Pro.

Flutter widget tests: the quota line text for free, Pro and zero. Generate at
zero opens the paywall. A 402 from `startGeneration` reaches the
`quotaExceeded` stage.

Manual demo check in sandbox: free ×2 → paywall → FPX sandbox bank → Pro
shown → a third design works → admin sees the payment.

## User flows (every path, end to end)

Each flow lists what the user does, what the server does, and what the user
sees. "Billing" means the `billing` object from section 2.

**F1. Free user with designs left generates a design**
1. Input screen opens → `GET /api/billing/me` → the line reads "2 of 2 free
   designs left this month".
2. Tap Generate → Loading → `POST /api/ai/generations` → 201,
   Generation `reserved`, `plan: free`.
3. `/vlm` (if there is a photo) → `vlmOk`. `/llm` → plan JSON OK →
   `counted`. `/ikea` ×≤4 → `/image`.
4. Report shown. Back on Input, billing is refetched → "1 of 2 free designs
   left this month".

**F2. Free user at 0 taps Generate**
1. The line reads "No free designs left. Resets 1 Jan". Tapping Generate
   opens the paywall, and no request is made.
2. Paywall:
   - payments enabled for this account → "Pay with FPX" (F3);
   - otherwise → "Pro is coming soon" plus the reset date.
3. "Maybe later" closes it. Nothing changes.
4. If the screen was stale (another device used the last slot),
   `POST /generations` returns 402 → stage `quotaExceeded` → Loading pops
   back to Input and opens the paywall.

**F3. Successful payment (installed PWA on a phone)**
1. Paywall → "Pay with FPX" → `POST /api/billing/checkout`:
   - the server checks it is allowed (configured, allowlisted in sandbox,
     under 5 per hour);
   - it creates `Payment pending`, creates the Bayarcash intent, and returns
     `{ url }`.
2. The app saves `{ userId, orderNumber, startedAt }` as the pending checkout
   in `shared_preferences`, then opens the URL. The bank page opens over the
   PWA (Custom Tab or Safari).
3. The user picks a bank and pays.
4. Bayarcash → `POST /api/billing/callback` → checksum OK, amount OK,
   status 3 → `Payment paid` → pass created → `user.proUntil` set.
5. Bayarcash redirects the browser → `/api/billing/return` → "Payment
   successful. You can close this page and go back to the app."
6. The user closes it, and the PWA resumes. A pending checkout exists for
   this user → poll `/billing/me` → plan is `pro` → snackbar "You're on Pro
   until 1 Feb" → the pending checkout is cleared → the line reads "25 of 25
   designs left · Pro until 1 Feb".
7. If the user taps "Open ForgeRoom" instead, and it opens in a plain browser
   tab that isn't signed in (common on iOS): the app shows sign-in, and
   `?payment=` is ignored for a signed-out user. Once they go back to the
   PWA, step 6 runs.

**F4. Payment failed, cancelled, or the bank page closed**
1. Failed or cancelled: the callback (status 2/4/5) → `Payment failed` or
   `cancelled`. The return page reads "Payment failed or cancelled. You were
   not charged."
2. The PWA resumes → poll → `billing.lastPayment.status` is `failed` or
   `cancelled` → snackbar "Payment not completed. You were not charged" →
   the pending checkout is cleared. The user can try again.
3. Bank page simply closed, with no callback: `lastPayment` stays `pending`.
   After 30s of polling, the snackbar reads "Payment not confirmed yet". The
   pending checkout is **kept**, and every later resume checks again until
   the status is final or it is 24h old. The admin shows it as "Abandoned"
   after 1 hour.

**F5. Paid, but Pro does not show up**
1. The callback is late. If it arrives later, the next resume or Input-screen
   refetch shows Pro (F3 step 6 also runs on any later resume while the
   pending checkout is less than 24h old).
2. The callback never arrives. The user contacts support (refund-policy text)
   → admin opens Payments, sees the order "Abandoned", checks the Bayarcash
   console → "Grant 30 days Pro" on the user.
3. Success arrives after a failure callback → it is still applied, exactly
   once (section 3).

**F6. Pro user**
1. With designs left: the same as F1, counted against the pass. Profile
   shows "Add 30 days · starts today, your N designs carry over" → F3.
2. At 0: "You've used all 25 designs in this pass" → paywall:
   - payments enabled → "Pay with FPX" → F3, and the new pass starts now;
   - otherwise → "New passes aren't available right now. Your pass ends on
     1 Feb."
3. After buying with 3 left: the line reads "28 of 28 designs left · Pro
   until <today + 30 days>".

**F7. The pass ends**
1. `periodEnd` passes → the next `billing` read is `free`. Free usage is
   counted from `plan: free` Generations this KL month only.
2. A run started just before the end keeps `plan: pro` and counts against the
   old pass.

**F8. A run that goes wrong**

| What happens | Result |
|---|---|
| `/vlm` error or refusal | `released`. Error screen. Not counted |
| `/vlm` 503 (no key) | stays `reserved`, mock analysis, run continues |
| `/llm` error, refusal, 503, cut-off or bad JSON | `released`. Error screen (or mock in demo mode). Not counted |
| `/ikea` fails | product falls back to a search link. Still counted |
| `/image` fails | placeholder image. Still counted |
| App closed before `/llm` was sent | without `vlmOk` the slot comes back after 15 min; with `vlmOk` it counts |
| App closed after `/llm` succeeded | counted. The design is lost if the user did not save it (accepted) |
| Old cached app (no ticket) | 403 → "Please close and reopen the app to update" |

**F9. Two devices, last slot**
Both tap Generate at the same moment → exactly one 201 (section 1.5). The
other gets 402 → F2 step 4.

**F10. Admin**
1. Grant: user detail → "Grant 30 days Pro" → pass per section 2 → audit
   `user.grant_pro`. The user's app shows Pro at the next billing read.
2. End: "End Pro" → passes cut to now → audit `user.end_pro` → the user is
   free at the next read. A run already in flight still finishes.

**F11. Sign out, or switch accounts on the same phone**
The pending checkout is stored with its `userId`. It is cleared on sign-out
and ignored if it belongs to a different user, so user B never gets user A's
"You're on Pro" message or polling.

**F12. Account deleted**
1. With a pending checkout: the payment may still succeed later → `paid`,
   with no user and no pass, and it is logged. Admin and support handle any
   refund outside the app.
2. Generations are deleted. Payments are kept, unlinked (section 4).

**F13. Suspended account**
`authRequired` already returns 403 on every call, including billing and the
generation start, so nothing new is needed.

**F14. New month while the app is open**
The Input screen refetches billing every time it opens, so after midnight on
the 1st the line shows the new quota. The server always uses the time of the
request, never the client's.

## Known limits (accepted)

- **Multiple accounts.** One person can register several emails and get 2
  free designs on each. Registration doesn't verify the email. Accepted for a
  PSM demo. The upgrade path is email verification at sign-up (the OTP mailer
  already exists for forgot-password).
- **Return page styling.** The return page is a plain HTML page served under
  helmet's default CSP. Inline styles and an https font link are allowed, but
  inline `<script>` is not. The page needs no script.

## Effects on existing code the builder must handle

- Ten test files build `DesignFlowProvider` (e.g.
  `test/design_pipeline_demo_test.dart`, `test/loading_screen_test.dart`).
  They need a fake billing service that hands out a generation id.
- The live-pipeline test harness (temporary `test/_live_pipeline_run.dart`
  approach) must now call `POST /api/ai/generations` first. The test user is
  free, so after two runs it must be granted Pro from the admin panel.
- `deleteAccount` changes, see section 4.

## Later: Direct Debit (not in this build)

FPX Direct Debit (`payment_channel = 3`) would add a mandate per user. Each
successful monthly deduction callback creates a `Payment` with
`source: 'direct_debit'` and a pass, exactly like section 3. The quota and the
app do not change.

## Left to the builder

- The concurrency mechanism for `POST /generations` (section 1.5).
- Whether to also re-check pending payments with Bayarcash's
  transaction-by-order-number endpoint.
- How the generation id reaches the four services (per-service header or
  `authHeaders`).
- Exact layout and styling of the paywall and Plan section, following the
  linen & clay theme already in the app.
- Confirming the Bayarcash body encoding (form vs JSON) and the response keys
  with one sandbox call before building the checkout on them.
