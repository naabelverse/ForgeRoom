# Design ratings + saved room photo Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let users rate each saved design (👍 / 👎 with reasons and a note), show the stats in admin, and store the original room photo (owner-only) so Before/After works from History.

**Architecture:** Backend adds `Image.private` with an owner-only read route, a `rating` sub-document on `Design` with a PATCH route, and two admin read paths built on one pure `summarizeRatings` helper. The Flutter app uploads the photo privately on Save, fetches it for saved designs, and shows a rating card (mockup A) under the Before/After image. Admin gets an Overview card and a "Design ratings" tab in Feedback.

**Tech Stack:** Node/Express + Mongoose (`node --test`), Flutter (app + admin, `flutter test`), provider, http.

**Spec:** `docs/superpowers/specs/2026-12-05-design-ratings-and-room-photo-design.md`

## Global Constraints

- Reason codes, exactly, in this order: `render_mismatch` "Render doesn't match my room", `furniture_fit` "Furniture doesn't fit", `wrong_style` "Not the style I wanted", `over_budget` "Over my budget", `other` "Other".
- Rating `value` is `'up'` or `'down'`; comment trimmed, ≤ 500 chars; reasons kept only for `down`.
- App copy: "How's this design?", "Love it", "Not quite", "What was off?", "Pick any", "Anything else? (optional)", "Send".
- Privacy sentence, exactly: "If you save a design, your original room photo is stored with it so you can compare before and after. Only you can see it, and it is deleted when you delete the design or your account."
- A private image is never served by the public `GET /api/images/:id`, and never to anyone but `Image.userId`.
- Backend tests must never see the real keys in `backend/.env` (tests set env before `require('../server')`, as `api.test.js` does).
- Follow existing patterns: route stubs like `api.test.js` "PATCH … bought"; `StorageService._patchDesign`; admin `PagedList` + `AdminTable` like `feedback_screen.dart`.

## Review Focus

1. Another user's token on `GET /api/images/:id/own` → 404, not the bytes (Task 1 test).
2. Photo upload fails on Save → design still saves, without `roomPhotoUrl` (Task 4 test).
3. A saved design opened from History whose photo fetch fails (404 / offline) → Report shows the render only, no error (Task 5 test).
4. `PATCH rating` with `reasons` on an `up`, duplicate reasons, or an unknown code → reasons dropped for `up`, de-duplicated, 400 for unknown (Task 2 test).
5. Admin with zero ratings → Overview card reads "No design ratings yet." and no divide-by-zero (Task 3 + Task 6 tests).

---

### Task 1: Private room photos + delete cleanup (backend)

**Files:**
- Modify: `backend/models/Image.js` (add `private`)
- Modify: `backend/routes/images.js`
- Modify: `backend/routes/designs.js:48-56` (user DELETE)
- Test: `backend/test/api.test.js`

**Interfaces:**
- Produces: `POST /api/images?private=1` → 201 `{ id, url }` (same `url` shape `…/api/images/<id>`); `GET /api/images/:id` → 404 when private; `GET /api/images/:id/own` (authRequired) → bytes only when `img.userId` equals `req.userId`, else 404; `Cache-Control: private, max-age=86400`, same `nosniff` + CSP headers as the public route.
- Produces: `DELETE /api/designs/:id` also deletes the `Image` rows parsed by `parseImageId` (from `backend/utils/admin.js`) out of `generatedImageUrl` and `roomPhotoUrl`, filtered to `userId: req.userId`.

- [ ] **Step 1: Write the failing tests** in `api.test.js` (stub `Image.create` / `Image.findById` / `Image.deleteMany` and `Design.findOneAndDelete` the way the "bought" test stubs `Design.findOne`):
  - `'private images: upload flag, public 404, owner-only /own'`: POST with `?private=1` → `Image.create` got `private: true`; POST without it → `private: false`; public GET of a private image → 404; `/own` without token → 401; `/own` with another user's token → 404; `/own` with the owner's token → 200, body equals the stored bytes, `cache-control` contains `private`; `/own` on a public image of the owner → 200.
  - `'DELETE design removes its render and room photo images'`: design with both urls → `Image.deleteMany` called with both ids and `userId: USER_ID`; a design with a non-stored url (`https://example.com/x.png`) → `deleteMany` not called for it; unknown id → 404.
- [ ] **Step 2: Run** `cd backend && node --test test/api.test.js` → the new tests FAIL.
- [ ] **Step 3: Implement.** `private: { type: Boolean, default: false }` on `Image`. POST reads `req.query.private === '1'`. Public GET: `if (!img || !img.data || img.private) return 404`. Add `router.get('/:id/own', authRequired, …)` comparing `String(img.userId) === String(req.userId)`. User DELETE: `Design.findOneAndDelete({ _id, userId })`, then `Image.deleteMany({ _id: { $in: ids }, userId: req.userId })` when `ids.length`.
- [ ] **Step 4: Run** `cd backend && node --test` → all PASS.
- [ ] **Step 5: Commit** `git commit -m "Store room photos as owner-only images; deleting a design removes its images"`

### Task 2: Design rating — validation, schema, PATCH route (backend)

**Files:**
- Create: `backend/utils/designRating.js`
- Modify: `backend/models/Design.js` (add `rating`)
- Modify: `backend/routes/designs.js` (add PATCH)
- Test: `backend/test/design-rating.test.js` (new, pure), `backend/test/api.test.js` (route)

**Interfaces:**
- Produces: `RATING_REASONS` (array, Global Constraints order); `parseRating(body) -> { rating: { value, reasons, comment, ratedAt: Date } } | { error: string }`; `summarizeRatings(designs: [{ style, rating }]) -> { up, down, reasons: { [code]: n } (every code present, 0 if none), byStyle: [{ style, up, total }] (total desc, then style asc; missing style → 'Other') }`.
- Produces: `Design.rating` sub-schema `{ value: enum ['up','down'], reasons: [String], comment: { maxlength: 500 }, ratedAt: Date }`, `_id: false`, `default: undefined` (absent until rated).
- Produces: `PATCH /api/designs/:id/rating` body `{ value, reasons?, comment? }` → 200 `{ design }`; 400 `{ error }` from `parseRating`; 404 when not the owner's or bad id.

- [ ] **Step 1: Write failing pure tests** in `design-rating.test.js`:
  - `parseRating({ value: 'up', reasons: ['other'] })` → `reasons` `[]`.
  - `parseRating({ value: 'down', reasons: ['wrong_style', 'wrong_style', 'other'], comment: '  big sofa  ' })` → reasons `['wrong_style','other']`, comment `'big sofa'`, `ratedAt` a Date.
  - errors for: `{}`, `{ value: 'meh' }`, `{ value: 'down', reasons: ['nope'] }`, `{ value: 'down', reasons: 'other' }`, comment of 501 chars, comment not a string.
  - `summarizeRatings([])` → `{ up: 0, down: 0, reasons: { render_mismatch: 0, furniture_fit: 0, wrong_style: 0, over_budget: 0, other: 0 }, byStyle: [] }`.
  - `summarizeRatings` over `Japandi up, Japandi down [wrong_style], Modern up, (no style) down [other, wrong_style]` → up 2, down 2, `wrong_style: 2`, `other: 1`, byStyle `[{Japandi,1,2},{Modern,1,1},{Other,0,1}]`.
- [ ] **Step 2: Write failing route test** in `api.test.js`, `'PATCH rating validates, checks the owner and saves'`, stubbing `Design.findOne` like the "bought" test: 400 on `{ value: 'meh' }`; 404 for another id and `'not-an-id'`; 200 on `{ value: 'down', reasons: ['over_budget'], comment: 'x' }` with the saved doc's `rating.value === 'down'` and `rating.reasons` `['over_budget']`; a second PATCH `{ value: 'up' }` replaces it (`reasons` `[]`).
- [ ] **Step 3: Run** `cd backend && node --test` → new tests FAIL.
- [ ] **Step 4: Implement** `designRating.js`, the schema field, and the route (`findOne({ _id, userId })`, set `design.rating`, `save()`, return `{ design }`; CastError → 404 as the swap route does).
- [ ] **Step 5: Run** `cd backend && node --test` → all PASS.
- [ ] **Step 6: Commit** `git commit -m "Add per-design rating: validation, schema and PATCH route"`

### Task 3: Admin rating stats (backend)

**Files:**
- Modify: `backend/routes/admin.js` (overview + new list route)
- Test: `backend/test/admin.test.js`

**Interfaces:**
- Consumes: `summarizeRatings` (Task 2).
- Produces: overview JSON gains `designRatings: summarizeRatings(rated)` where `rated = Design.find({ 'rating.value': { $exists: true } }).select('style rating').lean()` (add `// ponytail: loads every rated design; switch to $group if ratings pass ~10k`).
- Produces: `GET /api/admin/design-ratings?value=up|down&page=&limit=` → the same list shape `/api/admin/feedback` returns (via `pageParams`), items = designs with a rating, selected `title style roomType rating userId createdAt`, owner populated like feedback, sorted `rating.ratedAt` desc; plus `stats: summarizeRatings(all rated)` (stats ignore the `value` filter). Bad `value` → treated as no filter.

- [ ] **Step 1: Write failing tests** in `admin.test.js`, following how it tests `/feedback`: overview includes `designRatings` with all five reason keys; `/design-ratings` without admin token → 401/403 as other admin routes; with `value=down` the query filters `rating.value: 'down'`; response has `stats.up`/`stats.down`/`stats.byStyle`.
- [ ] **Step 2: Run** `cd backend && node --test test/admin.test.js` → FAIL.
- [ ] **Step 3: Implement** both.
- [ ] **Step 4: Run** `cd backend && node --test` → all PASS.
- [ ] **Step 5: Commit** `git commit -m "Admin: design rating stats on Overview and a design ratings list"`

### Task 4: App data layer — rating model, private upload on Save, photo fetch

**Files:**
- Create: `lib/models/design_rating.dart`
- Modify: `lib/models/design_report.dart` (field `rating`)
- Modify: `lib/services/storage_service.dart`
- Modify: `lib/providers/design_flow_provider.dart`
- Test: `test/design_rating_test.dart` (new)

**Interfaces:**
- Produces: `class DesignRating { final bool liked; final List<String> reasons; final String comment; final DateTime? ratedAt; factory DesignRating.fromJson(Map<String, dynamic>); Map<String, dynamic> toJson() /* {value:'up'|'down', reasons, comment} */ }` and `const Map<String, String> ratingReasons` (code → label, Global Constraints order).
- Produces: `DesignReport.rating` (`DesignRating?`) in constructor, `fromJson` (`json['rating']` map or null), `toJson` (omit when null), `copyWith`.
- Produces: `StorageService.uploadImage(Uint8List bytes, {String contentType = 'image/png', bool private = false})` (adds `?private=1`); `Future<Uint8List?> fetchOwnImage(String url)` (GET `'$url/own'` with `authHeaders(json: false)`, null on non-200 or throw); `Future<DesignReport> rateDesign(String id, DesignRating r)` via `_patchDesign('$id/rating', r.toJson())`.
- Produces: `String imageContentType(Uint8List b)` top-level in `design_flow_provider.dart`: PNG magic `89 50 4E 47` → `image/png`, `52 49 46 46 …57 45 42 50` (bytes 8–11) → `image/webp`, else `image/jpeg`.
- Produces: `DesignFlowProvider.saveCurrentReport()` — when `r.localId != null && roomPhoto != null && r.roomPhotoUrl == null`, uploads `roomPhoto` with `private: true` and `imageContentType`, saves with `roomPhotoUrl`; any upload error → save without it.
- Produces: `Future<void> rateCurrentReport(DesignRating rating)` — `report = (await storage.rateDesign(report!.id!, rating)).copyWith(localId: report!.localId)`, replaces the same-id entry in `history`, notifies; errors propagate.
- Produces: `Future<Uint8List?> loadRoomPhoto(DesignReport r)` — null when `r.roomPhotoUrl` is empty, else `storage.fetchOwnImage`.

- [ ] **Step 1: Write failing tests** in `test/design_rating_test.dart` (fake `StorageService` subclass like `test/swap_flow_test.dart`'s `_Storage`):
  - `DesignRating` round-trip: `fromJson({'value':'down','reasons':['other'],'comment':'x','ratedAt':'2026-12-05T00:00:00.000Z'})` → `liked == false`, `toJson()` equals `{'value':'down','reasons':['other'],'comment':'x'}`; `DesignReport.fromJson` without `rating` → `rating == null`, `toJson` has no `rating` key.
  - `imageContentType`: PNG header → `image/png`; `FF D8 FF` → `image/jpeg`; RIFF…WEBP → `image/webp`.
  - `saveCurrentReport` with a fresh report and `roomPhoto` → fake `uploadImage` called once with `private: true`, saved report's `roomPhotoUrl` is the returned url.
  - `saveCurrentReport` when `uploadImage` throws → `saveDesign` still called, `roomPhotoUrl` null, no throw.
  - `saveCurrentReport` for a report without `localId` (opened from History) → no upload.
  - `rateCurrentReport` → `report.rating.liked` and the matching `history` entry updated; `localId` kept.
- [ ] **Step 2: Run** `flutter test test/design_rating_test.dart` → FAIL.
- [ ] **Step 3: Implement** the interfaces above.
- [ ] **Step 4: Run** `flutter test` → all PASS.
- [ ] **Step 5: Commit** `git commit -m "App: rating model, private room photo upload on Save, owner photo fetch"`

### Task 5: Report screen — rating card (mockup A), History Before/After, privacy text

**Files:**
- Create: `lib/widgets/design_rating_card.dart`
- Modify: `lib/screens/report_screen.dart` (around `_BeforeAfter` at ~line 111 and `before` at ~line 62)
- Modify: `lib/widgets/legal_content.dart:59`
- Test: `test/report_screen_test.dart`, `test/legal_pro_test.dart` (or a new `test/legal_photo_test.dart`)

**Interfaces:**
- Consumes: `DesignRating`, `ratingReasons`, `rateCurrentReport`, `loadRoomPhoto` (Task 4).
- Produces: `DesignRatingCard({Key? key, required DesignRating? rating, required Future<void> Function(DesignRating) onSubmit})`.

Card behaviour (mockup A, https://claude.ai/artifact/5DzpZXeZH4uGeK4rQiNc3y#artboard-Main): title "How's this design?"; two pill buttons "Love it" / "Not quite" (selected = clayTint fill, clay border); "Love it" submits `liked: true` at once; "Not quite" reveals "What was off?" + "Pick any", one `FilterChip` per `ratingReasons` entry, a "Anything else? (optional)" field (`maxLength: 500`), and "Send" which submits `liked: false`. While submitting, buttons are disabled; on error show a SnackBar "Couldn't save your rating. Try again." and keep the selection. An existing rating pre-selects its button (and chips/comment for `down`). After a successful submit show "Thanks for your rating." under the buttons.

Report changes: show the card right after the `_BeforeAfter` block only when `r.id != null` (between image and title). `before` = in-memory photo as today, else bytes from `loadRoomPhoto(r)` loaded once per report id in `_ReportScreenState` (null on failure → render only).

- [ ] **Step 1: Write failing widget tests** in `report_screen_test.dart`:
  - `'rating card is hidden until the design is saved'`: report with `id: null` → no "How's this design?"; with `id: 'd1'` → shown.
  - `'Love it submits a liked rating'` (fake storage records `rateDesign`) → called with `liked == true`; "Thanks for your rating." shown.
  - `'Not quite shows reasons and sends them with the note'`: tap "Not quite", tap "Over my budget", enter "too pricey", tap "Send" → `rateDesign` got `liked == false`, reasons `['over_budget']`, comment `'too pricey'`.
  - `'a saved design shows its stored room photo in Before/After'`: report `id: 'd1'`, `roomPhotoUrl` set, no `localId`; fake `fetchOwnImage` returns PNG bytes → an `Image.memory` is present after `pumpAndSettle`.
  - `'a failed photo fetch shows the render only'`: `fetchOwnImage` returns null → no "Before" label, no error text.
  - Legal: the Privacy text contains the exact Global Constraints sentence and not "is not stored".
- [ ] **Step 2: Run** `flutter test test/report_screen_test.dart` → FAIL.
- [ ] **Step 3: Implement** the card, the Report wiring and the privacy sentence.
- [ ] **Step 4: Run** `flutter test` and `flutter analyze` → PASS, no new issues.
- [ ] **Step 5: Commit** `git commit -m "Report: rate a saved design; Before/After from History; privacy text"`

### Task 6: Admin UI — Overview card, Design ratings tab, no room photo in Designs

**Files:**
- Create: `lib/admin/screens/design_ratings_view.dart`
- Modify: `lib/admin/screens/overview_screen.dart` (new card, near `_ratingsCard` ~line 168)
- Modify: `lib/admin/screens/feedback_screen.dart` (tab switch)
- Modify: `lib/admin/screens/designs_screen.dart:257-260` (remove the room photo block)
- Test: `test/admin/overview_screen_test.dart`, `test/admin/design_ratings_view_test.dart` (new)

**Interfaces:**
- Consumes: overview `designRatings`, `GET /api/admin/design-ratings` (Task 3); `ratingReasons` labels (Task 4) — import from `lib/models/design_rating.dart`.
- Produces: `DesignRatingsView` (stateful, `PagedList` with `listPath => '/api/admin/design-ratings'`).

Overview card "Design ratings" (mockup https://claude.ai/artifact/5DzpZXeZH4uGeK4rQiNc3y#artboard-Admin): `round(100 * up / (up + down))%` + "liked · from N ratings", `BarList` of the five reasons (labels from `ratingReasons`), button "View all" → `widget.onNavigate(AdminSection.feedback)`. With `up + down == 0`: "No design ratings yet." Lay it out with the existing `_TwoUp` row pattern. Feedback screen: two pills "App ratings" (today's content, default) / "Design ratings" (`DesignRatingsView`) under the header. `DesignRatingsView`: filter All / Liked / Not quite (→ `value=` none/up/down), "Liked by style" tiles from `stats.byStyle` (`style`, `n%` of `total`), `AdminTable` columns User, Design (`style · roomType`), Rating ("Liked" olive / "Not quite" clayDeep), Reasons · note (labels joined by " · ", note on the next line), Date (`fmtDate … 'd MMM'`). Empty: "No design ratings match these filters."

- [ ] **Step 1: Write failing tests** with `admin_test_utils.dart`: overview with `designRatings {up:3, down:1, reasons:{over_budget:1,…}}` shows "75%" and "from 4 ratings"; with zeros shows "No design ratings yet."; `DesignRatingsView` with one `down` row shows "Not quite", "Over my budget" and its note; tapping "Liked" requests `value=up`.
- [ ] **Step 2: Run** `flutter test test/admin` → FAIL.
- [ ] **Step 3: Implement**; check the table at 1024 px wide does not overflow (a widget test at `Size(1024, 800)` is enough).
- [ ] **Step 4: Run** `flutter test` and `flutter analyze` → PASS.
- [ ] **Step 5: Commit** `git commit -m "Admin: design ratings card, Feedback tab, hide room photos"`

### Task 7: Deploy and live check

Follow memory `production-check` / `forgeroom-deployment` for the commands.

- [ ] **Step 1:** Push the branch, open the PR, merge after the user says yes.
- [ ] **Step 2:** Deploy backend, then web, then admin; confirm live `main.dart.js` md5 matches the local build for web and admin.
- [ ] **Step 3:** Free curl checks: `GET /api/images/<private id>` → 404; `/own` without token → 401.
- [ ] **Step 4:** Live run with a temp `@example.com` account (one real design, ~$0.08): Save → design has `roomPhotoUrl`; reopen from History → Before/After shows the photo; rate 👎 with a reason + note; admin Overview card and Feedback → Design ratings show it; a second account's token on `/own` → 404; delete the design → both image ids 404 on `/own`.
- [ ] **Step 5:** Delete the temp account(s); confirm production user count is back to before.
