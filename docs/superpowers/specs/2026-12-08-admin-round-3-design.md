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

## PR B (outline; details after the mockups)

- **2. Design detail:** `GET /api/admin/designs/:id` already returns the whole design; build a screen or dialog from the Designs list (photo, render, plan, furniture, palette, budget, rating, owner).
- **3. IKEA cache:** list the `IkeaCache` keywords (product count, cached time, expiry at 24 h); clear one or all; this month's quota use.
- **4. Funnel:** sign-ups → first design → second design → Pro, from User, Design and Payment, for a chosen month.

## PR C (outline; details after the mockups)

- **5a:** a Styles page listing the 21 styles from the app catalogue with their photos, designs per style and 👍/👎 ratings, plus a Hide/Show switch. Hidden names are stored in `AppSettings`, and the app filters them out. How the app reads the list is designed after the mockup.

## Left to the builder

Column order inside each CSV, the exact copy, test file placement.
