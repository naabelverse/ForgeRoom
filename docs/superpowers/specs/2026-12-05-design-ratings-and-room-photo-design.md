# Design ratings + saved room photo (Before/After from History)

Date: 2026-12-05 · Status: approved 2026-12-05
Mockups: https://claude.ai/artifact/5DzpZXeZH4uGeK4rQiNc3y (user picked **A**)

## Why

- **Ratings:** measure how users feel about each design, with reasons, so the PSM
  evaluation chapter has real satisfaction data (% liked, top complaints, by style).
- **Room photo:** the Before/After slider already exists (`_BeforeAfter` in
  `lib/screens/report_screen.dart`) but only for the design just generated, because the
  original photo lives in memory. Saving the photo makes the slider work from History too.

## Goals / non-goals

- Goal: one 👍/👎 rating per saved design, with reason chips and an optional note on 👎.
- Goal: admin sees % liked, top reasons, % liked by style, and every rating.
- Goal: the original photo is stored with a saved design and **only its owner** can view it.
- Non-goal: changing the app-wide "Rate ForgeRoom" 1–5 stars (stays as is).
- Non-goal: Before/After for designs saved before this ships (their photo was never stored).
- Non-goal: using the stored photo for Swap re-render or the PDF.
- Anti-goal: a room photo readable by anyone with the link, or by admins.

## Approaches considered

- **Photo storage:** A) store, owner-only (picked); B) store like renders, public by link
  (rejected: real home photos must not be public); C) don't store (rejected: no feature).
- **👎 follow-up:** A) reason chips + note (picked: countable for PSM); B) note only.
- **Rating card placement:** A) card under the photo (picked: most seen, most ratings);
  B) card at the end of the report; C) thumbs in the footer + sheet.

## Design

### Room photo (owner-only)

- **Upload on Save**, not on generate: in `DesignFlowProvider.saveCurrentReport`, if the
  report is the fresh one (`localId != null`) and `roomPhoto != null`, upload it as a
  private image, then save the design with `roomPhotoUrl` set. If the photo upload fails,
  still save the design without it (never block Save).
- **Backend `Image`:** new `private: Boolean` (default false). `POST /api/images?private=1`
  stores a private image. Public `GET /api/images/:id` returns 404 for a private image.
  New `GET /api/images/:id/own` (authRequired) serves it only when `img.userId === req.userId`,
  with `Cache-Control: private`. The check is on the image's owner, so a forged
  `roomPhotoUrl` on someone else's image id gets nothing.
- **App:** when a saved design with `roomPhotoUrl` is opened (no in-memory photo), fetch the
  bytes from `…/own` with the auth header and pass them to the existing `_BeforeAfter`
  (it already takes `Uint8List`). On failure, show the render only, as today.
- **Delete:** `DELETE /api/designs/:id` (user) also deletes the Image rows its
  `generatedImageUrl` and `roomPhotoUrl` point at, like the admin delete already does
  (reuse its `parseImageId`). This also fixes renders being left behind today.
  Account deletion already deletes all of a user's images.
- **Admin Designs screen:** stop showing `roomPhotoUrl` (it would 404); render only.
- **Privacy Policy** (`lib/widgets/legal_content.dart`): replace "Your original room photo is
  used only to create your design and is not stored." with: "If you save a design, your
  original room photo is stored with it so you can compare before and after. Only you can
  see it, and it is deleted when you delete the design or your account."

### Design rating

- **Data** on `Design`: `rating: { value: 'up'|'down', reasons: [String], comment: String
  (≤500), ratedAt: Date }`, absent until rated. Reason codes, fixed:
  `render_mismatch` "Render doesn't match my room", `furniture_fit` "Furniture doesn't fit",
  `wrong_style` "Not the style I wanted", `over_budget` "Over my budget", `other` "Other".
- **Endpoint:** `PATCH /api/designs/:id/rating { value, reasons?, comment? }`, owner only
  (404 otherwise). 400 for a bad value, an unknown reason, or a comment over 500. Reasons
  are kept only for `down`. Re-rating replaces the old rating.
- **App (option A):** a "How's this design?" card right under the Before/After image, shown
  only for a **saved** design (`id != null`), i.e. after Save and in History. "Love it" saves
  at once; "Not quite" opens reason chips (multi-select), "Anything else? (optional)" and
  Send. The card shows the current rating and lets the user change it.
- **Admin:**
  - Overview: a "Design ratings" card: % liked, count, bars for 👎 reasons, "View all".
  - Feedback screen: tabs "App ratings" (today's list) and "Design ratings": filter
    All / Liked / Not quite, % liked per style, then rows (user, style · room, rating,
    reasons + note, date). (Opening the design from a row is left out: admin has no
    deep link to one design today.)
  - Backend: overview gains `designRatings { up, down, reasons{code:n} }`; new
    `GET /api/admin/design-ratings?value=&page=&limit=` returning rows plus `byStyle`.

## Constraints

- Atlas M0 (512 MB): a photo (≤1600 px, JPEG q85, ~0.3–0.5 MB) per saved design roughly
  doubles image storage per design. Acceptable for the PSM user count.
- Backend tests must never read the real API keys in `backend/.env`.
- Deploy backend + web + admin; check live with a temp account, then delete it.

## Left to the builder

- Photo content type (JPEG vs PNG) from the picked bytes; widget layout details matching
  mockup A; admin table widths at 1024 px; test names and placement.
