# Admin console round 3 — design

**Date:** 2026-12-08
**For:** the PSM demo and report. Each feature must be easy to show and explain; none needs to carry heavy day-to-day use.

## Scope

| # | Feature | PR |
|---|---------|----|
| 1 | CSV export for Payments and Support | A |
| 7 | "AI designs are paused" item on the Overview | A |
| 2 | Full design detail view | B |
| 3 | IKEA cache management | B |
| 4 | Sign-up → Pro funnel | B |
| 5 | Style catalogue: view + hide/show (option 5a) | C |
| 6 | Refunds + Bayarcash re-check | **deferred**: Phase 2 Bayarcash is not built (waiting on sandbox keys) and production Payments is empty |

## Approaches (decided 2026-12-08)

- **Delivery:** three PRs, one after another (picked), rather than one big PR. A big PR is harder to review, and one problem would block every feature.
- **Style catalogue:** 5a, view + hide/show (picked). 5b (view only) lets the admin manage nothing. 5c (full editing with the catalogue moved to the DB and photo uploads) is a large, risky change to a stable app, too much for the PSM.
- **Mockups:** PR A follows existing patterns and needs none. PR B and PR C get a mockup canvas with 2–3 options each before building (the user's standing preference).

## Goals / non-goals / anti-goals

- Goals: every feature is visible in the console and covered by tests; each PR is deployed and live-checked.
- Non-goals: refunds (6); editing style names, text or photos (5c); streaming exports.
- Anti-goals: no fake data in production; no AI tokens spent on tests; PR A and PR B don't change the user app.

## PR A

### 1. CSV export (Payments, Support)

The `GET /api/admin/export/:kind` route and the `ExportButton` widget already handle users, designs and feedback. Add two kinds to `EXPORTS` in `backend/routes/admin.js`, newest first:

- `payments`: `order, user, email, amount, status, paidVia, periodStart, periodEnd, carryOver, created`. `paidVia` is the same text as the console's "Paid via" column: the bank name, else "Admin grant" / "FPX" / "Direct debit".
- `support`: `topic, message, user, email, status, replies, lastReply, emailed, created`. `topic` uses the console labels; `status` is open or resolved; `replies` is the count; `lastReply` is the time of the last reply or empty; `emailed` is yes or no.

A deleted owner exports with an empty user and email, like the existing exports (the `who()` helper). Add `ExportButton('payments')` and `ExportButton('support')` to those page headers.

### 7. "AI designs are paused" on the Overview

`buildAttention` gets `aiPaused = false` and `pauseMessage = ''`. When paused it adds:

- `level: 'warning'`, `kind: 'system'`, `key: 'paused'`
- title "AI designs are paused"
- body "Users can't start new designs." plus `Message shown: "<pauseMessage>"` when one is set
- meta "Settings", action "Open Settings"

As a warning system item it shows in the Overview banner and under the System tab. `sectionForAction('Open Settings')` goes to Settings.

Only `/stats` passes `aiPaused`. The hourly alert check (`utils/alerts.js`) does not, so pausing **sends no alert email**: an admin chose to pause.

### Tests

- Backend: both export kinds (header row, one row each, the BOM, a deleted owner); `buildAttention` with paused on and off, with and without a message; the alert check ignores the pause.
- Flutter: `sectionForAction('Open Settings')`; the Payments and Support headers have the export button.

## PR B

Mockup canvas: https://claude.ai/artifact/XcBGyrajaGZBfBS9Yzp3a5. On 2026-12-08 the user picked **2A, 3B, 4C**, kept room photos owner-only, and chose to show admin gifts on their own line in the funnel, outside the Pro count. PR B doesn't change the user app.

### Approaches

| Item | Options shown | Picked | Why |
| --- | --- | --- | --- |
| 2 Design detail | A fuller side panel · B full report page · C pop-up with tabs | **A** | Smallest change; keeps the list in view |
| 3 IKEA cache | A card on the Usage page · B its own page | **B** | Shows up as its own item in the menu for the demo |
| 4 Funnel | A bars for one month · B 6-month table · C bars plus a trend | **C** | Most to show in the demo |

### 2. Design detail: a fuller side panel (2A)

The backend doesn't change: `GET /api/admin/designs/:id` already returns the whole design. `_detailPanel` in `designs_screen.dart` gains:

- **Room photo:** it stays **owner-only**. This is the user's choice of 2026-12-05 (PR #129), confirmed again on 2026-12-08. No admin image route is added. When `roomPhotoUrl` is set, a line reads "Room photo: saved, only the owner can see it". The render stays at the top as it is today.
- **Chips** under the title, shown only when there is a value:
  - the size: `L × W × H m`, from `dimensions`, only the parts that are set
  - `Budget RM x`
  - `Favourite`
  - the rating: "Rated up" in the ok tone, or "Rated down · <reasons>" in the warning tone. Its `comment`, if any, goes on a muted line below the chips.
- **Furniture:**
  - The heading shows the plan total against the budget ("Furniture · RM 2,140 of RM 3,000") with a thin bar. With no budget, the heading shows just the total.
  - Each row has a 34 px thumbnail (`imageUrl`, a blank box if it fails), the name, `price · retailer`, "N alternatives" when there are any, and a "Bought" chip when `bought`.
  - Prices use the app's `lib/utils/price_format.dart` (`showPrice`, `formatEstimatedTotal`, `checkBudget`), so the admin and the app show the same totals.
- Analysis, Layout, Decoration ideas, Owner, Created, the palette and Delete stay as they are.

### 3. IKEA cache: its own page (3B)

A new `AdminSection.ikeaCache` labelled "IKEA cache", right after "API usage" in the menu.

**Backend:**

- `GET /api/admin/ikea-cache` returns:
  - `items`: one per `IkeaCache` row, newest first. Each has `keyword`, `products` (as stored), `productCount`, `cachedAt` and `expiresAt` (= `cachedAt` + 24 h).
  - No quota numbers: the page reads them from the existing `GET /api/admin/usage` (`ikea: { used, cached, quota }`), so they are the API usage page's own numbers and nothing is copied.
- `DELETE /api/admin/ikea-cache/:keyword` removes one row and writes the audit entry `ikea.clear` with the keyword. It returns 404 if the row is gone.
- `DELETE /api/admin/ikea-cache` removes all rows and writes the audit entry `ikea.clear_all` with the count.

**Screen:**

- Three tiles on top:
  - "Quota used" `used / quota`, with the month
  - "Saved words" with the item count and "kept 24 h each"
  - "Cache hits" `cached`, with "searches that used no quota"
- Below them, a "Saved searches" card with a table: search word, products, saved, expires ("in 21 h"; "expiring" once past), and a Clear button.
- Clicking a row opens it and shows its products as tiles: picture, name, `showPrice(price)`. A word with 0 products shows "No IKEA results; the app shows a search link instead."
- "Clear all" sits in the card header.
- Both clears ask first with `confirmDestructive`. The body says "The next search for each word calls IKEA again and uses 1 of the N searches left this month." (singular for one word).
- Empty state: "No saved searches. Each IKEA search is saved here for 24 hours."

### 4. Sign-up → Pro funnel: bars plus a trend (4C)

A card on the Overview called "Sign-up → Pro", with a month picker that defaults to this KL month.

**Cohort:** the non-admin users created in the KL month. For each one:

- **Made a first / second design:** their design count is at least 1 / 2. The count is the larger of (a) their `Design` rows and (b) their `Generation` rows with `status: 'counted'` and `kind: 'design'`. Generations began on 2026-12-02, and Design rows disappear when a user deletes a design, so neither source alone is complete.
- **Bought Pro:** the user has a `Payment` with `status: 'paid'` and `source` `fpx` or `direct_debit`.
- **Gifted:** the user has a paid `source: 'admin'` Payment and no bought Pro. These users are not in the bars. The card shows them on one muted line: "+ N more got Pro as a gift from an admin (not counted)". The line is hidden when N is 0.

`GET /api/admin/funnel?month=YYYY-MM` returns:

```
{ month, steps: { signedUp, firstDesign, secondDesign, pro }, gifted,
  trend: [{ month, signedUp, pro }] }
```

- `trend` holds the 6 months ending at the chosen month, oldest first.
- A bad month gets 400, like `/usage`.

**Card:**

- Four bars with their counts: Signed up, 1st design, 2nd design, Pro. The Pro bar is in clay.
- The gift line.
- "Sign-up → Pro %, last 6 months" as a small line (reuse `Sparkline` if it fits). A month with no sign-ups is shown as 0.
- Prod has no paid passes yet, so the Pro bar reads 0. That is expected.

### Tests

- **Backend:**
  - Funnel: the cohort month and the KL edges; admins are left out; the design count uses the larger source; paid against gift against a cancelled payment; the trend's length and order; 400 on a bad month.
  - IKEA cache: the list's shape and expiry; clear one (404 when missing); clear all; the audit entries; the shared quota helper still gives `/usage` the same numbers.
- **Flutter:**
  - The detail panel shows the photo-private line, the chips, the rating and the budget heading, and hides each when its value is missing.
  - The IKEA cache page renders its tiles, rows and empty state.
  - The funnel card shows its bars, hides the gift line at 0, and shows the trend.
  - The new menu item exists.

### Left to the builder (PR B)

Where the funnel card sits on the Overview, the exact copy, how bars are drawn (plain widgets are fine), and test file placement.

## PR C: Styles page (5a)

Mockup canvas: https://claude.ai/artifact/6wy3YXaspcLUxUuyF1AwZE. On 2026-12-08 the user picked:

- **Layout B**: tiles on top, then a sortable table.
- **What hiding means (a)**: a hidden style is taken out of every place the app offers styles. Nothing is blocked on the server. Existing designs and their re-renders keep their style.
- **How the app reads the list (approach 1)**: a small public route of its own, fetched once when the app starts.

PR C is the first PR in this round that changes the user app.

### Approaches (decided 2026-12-08)

- **How the app gets the hidden list:**
  - **(1) `GET /api/styles` (picked).** A route of its own. It works signed in or out, and keeps an app setting out of user data.
  - (2) Add `hiddenStyles` to `/api/auth/me`. This mixes a setting into the profile, and the list only updates when the profile reloads.
  - (3) Put the list in the app build. An admin switch would then need a new app release.
- **What "hidden" means:**
  - **(a) Hidden from choosing (picked).**
  - (b) Also rejected by `/api/ai`. That needs more code, and it could break an app that hasn't fetched the list yet.
- **When a change reaches users:** the next time they open the app. There is no live push. The demo is: hide a style in the console, then reload the app.

### Data

- **`AppSettings.hiddenStyles: [String]`**, default `[]`. Add it to `DEFAULTS`.
- **The backend's copy of the 21 style names.** Put them in `backend/data/styles.json`, in the same order as `StyleCatalog.all`. The backend needs them to:
  - check names on PATCH
  - list styles that have no designs yet
  - enforce the last-style rule

  A Flutter test reads that JSON and checks it equals `StyleCatalog.all`, so the two lists can't drift apart.
- **Vibe and photo come from the app code.** The console imports `StyleCatalog.moodSuggestions` for each style's vibe ("No vibe" for Modern) and `styleImageUrl()` for its photo. The admin app already imports app code such as `AppConstants`.

### Backend

- **`GET /api/styles`**, public with no auth, under the existing `/api/` rate limiter.
  - Returns `{ hidden: [...] }`, keeping only known names.
  - Uses `AppSettings.current()`, so a failed read gives `[]` and the app shows every style.
- **`GET /api/admin/styles`** returns `{ styles: [{ name, designs, up, down }], hidden }`.
  - One `Design` aggregate, grouped by `style`, counts:
    - all designs
    - `rating.value === 'up'`
    - `rating.value === 'down'`
  - Every catalogue name is listed, in catalogue order, with zeros when it has no designs.
  - Designs with a style name not in the catalogue are left out.
  - Counts are **saved designs** only. Deleted designs drop out, and `Generation` has no style field. The page says so in one line.
- **`PATCH /api/admin/styles/:name`** takes `{ hidden: true|false }`.
  - 404 for a name not in the catalogue.
  - 400 when `hidden` isn't a boolean.
  - 409 for hiding the last shown style, with "At least one style must stay shown".
  - Uses `$addToSet` / `$pull` with upsert, so two quick clicks can't lose an update. Hiding a hidden style, or showing a shown one, succeeds with no change.
  - Audits `style.hide` / `style.show`, with target `style` and the name.
  - Returns the same body as the GET.

### Console: the Styles page

- **Where it sits:** a menu item **Styles** after Designs, in the screen `lib/admin/screens/styles_screen.dart`.
- **Tiles:**
  - **Shown to users** "N / 21", with the hidden names underneath, or "All shown".
  - **Most used:** the style with the most designs. A tie goes to catalogue order. "—" when there are no designs.
  - **Best liked / Least liked:** the highest and lowest % of 👍, among styles with **at least 3 ratings**. When none has 3, the tile says "Not enough ratings yet". (The threshold is my call, so one rating can't make a style "100% liked".)
- **Table columns:**
  - photo thumbnail
  - Style
  - Vibe
  - Designs
  - ↑
  - ↓
  - Liked: a bar plus the %, or "—" with no ratings
  - Users see it: a button reading "Shown · Hide" or "Hidden · Show"
- **Table behaviour:**
  - Clicking Style, Designs or Liked sorts by that column. The default is Designs, most first.
  - Hidden rows are faded.
- **Hide asks first:** "Hide `<name>` from users? It goes away from Explore, the style picker, the Surprise wheel and Home. Designs already made with `<name>` keep it and can still be edited. Users with `<name>` as their default style pick a style themselves instead."
- **Show doesn't ask.**
- **While saving, and on errors:** the button shows it's busy. On an error a snackbar shows the server's message and nothing changes.
- **Activity log:** "Hid style" / "Showed style".

### App: where styles are offered

- **A `HiddenStyles` ChangeNotifier**, added with the app's other providers.
  - On start it calls `GET /api/styles` with a 5-second timeout.
  - On any failure it keeps an empty set, so every style shows.
  - Its helpers are `isShown(name)` and `visible(list)`.
- **The six places:**
  1. **Explore grid** (all / vibe / search):
     - Hidden styles are filtered out.
     - A vibe chip with no shown styles is removed. If the vibe that's already picked loses all its styles, Explore acts as if no vibe is picked (my call).
     - The detail page's "related" row leaves out hidden styles.
  2. **Surprise wheel:** Explore passes only shown styles, and only vibes that still have one.
  3. **Input "featured" row:**
     - Popular and mood suggestions are filtered.
     - When every suggestion for a mood is hidden, it falls back to the filtered Popular set. There is no top-up to replace hidden ones.
     - The chosen `flow.style` is put in front only if it's shown.
  4. **"Browse all" sheet:** `StyleCatalog.all` is filtered.
  5. **Default style (Profile):**
     - The options leave out hidden styles.
     - A saved default that is now hidden resolves to **Auto**, the same as an unknown saved value today: no style is pre-picked.
     - The saved value is **not** overwritten, so if the admin shows the style again, the user's default comes back.
  6. **Home style chips:** the 4 fixed chips are filtered.
- **Not changed:** existing designs, Edit / re-render, the report, PDF and share, and `/api/ai`.

### Tests (PR C)

- **Backend:**
  - The public route: empty, some hidden, unknown names dropped, defaults on a failed read.
  - The admin GET: zeros for unused styles, up/down counts, unknown style names ignored, catalogue order.
  - PATCH: hide, show, doing it twice, 404, 400, 409 on the last style, the audit entries.
- **Flutter:**
  - `styles.json` equals `StyleCatalog.all`.
  - `HiddenStyles` loads and fails safely.
  - Each of the six places leaves out a hidden style.
  - A hidden default resolves to Auto, and the saved value is kept.
  - Styles page:
    - the tiles, including the 3-rating rule and the empty states
    - the sort
    - Hide asks first and Show doesn't
    - a 409 message is shown
    - the new menu item exists

### Left to the builder (PR C)

Exact copy, thumbnail size, how the liked bar is drawn, where the provider's `load()` is called, test file placement.

## Left to the builder

Column order inside each CSV, the exact copy, test file placement.
