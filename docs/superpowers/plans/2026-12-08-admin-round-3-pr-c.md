# Admin round 3 · PR C Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** a Styles page in the admin console (layout B: tiles + sortable table) with a Hide/Show switch per style, and the user app leaving hidden styles out of every place it offers styles.

**Architecture:**
- **Backend:**
  - `AppSettings.hiddenStyles` holds the hidden names.
  - `backend/data/styles.json` is the backend's copy of the 21 names.
  - A new public `GET /api/styles` serves the list.
  - Admin `GET /api/admin/styles` and `PATCH /api/admin/styles/:name` read and change it.
- **App:** a singleton `HiddenStyles` ChangeNotifier (`HiddenStyles.instance`, like `NotificationService.instance`).
  - It loads once at start, in the background.
  - Widgets listen with `ListenableBuilder`, so existing widget tests need no new provider. (A small change from the spec's "added with the app's providers". The behaviour is the same.)
- **Console:** one new screen, `styles_screen.dart`.

**Tech Stack:** Node/Express + Mongoose (`node --test`, models stubbed); Flutter app + Flutter web admin (`flutter test`, `MockClient`).

**Spec:** `docs/superpowers/specs/2026-12-08-admin-round-3-design.md` (section "PR C: Styles page (5a)")

## Global Constraints

- **Branch:** `admin-round-3c`, which already holds the spec commit. One PR.
- **Tests:** no AI tokens and no production writes in tests.
- **Formatting:** `dart format -l 120` on touched files only.
- **The 21 names:** exactly `StyleCatalog.all`, in its order, in `backend/data/styles.json`.
- **Fixed copy:**
  - Menu "Styles"
  - Tiles "Shown to users", "Most used", "Best liked", "Least liked", "All shown", "Not enough ratings yet"
  - Column "Users see it"; buttons "Shown · Hide" / "Hidden · Show"
  - Count note "Counts are from saved designs. Deleted designs are not counted."
  - Hide dialog title "Hide `<name>` from users?"
  - Hide dialog body: "It goes away from Explore, the style picker, the Surprise wheel and Home. Designs already made with `<name>` keep it and can still be edited. Users with `<name>` as their default style pick a style themselves instead."
  - 409 error "At least one style must stay shown"
  - Activity labels "Hid style" / "Showed style"
- **Liked % and the 3-rating rule:** liked % = `round(100 * up / (up + down))`. A style counts for the Best liked / Least liked tiles only when `up + down >= 3`.
- **When the list fails to load:** if `GET /api/styles` fails or takes more than 5 s, the app shows every style.
- **Out of scope:**
  - `/api/ai`
  - existing designs, re-render, report, PDF and share
  - the Designs page style filter (the user said leave it out)

## Review Focus

- **"Coastal / Hamptons" has a slash.** The console must send it as `Uri.encodeComponent(name)` (`Coastal%20%2F%20Hamptons`), and the route must match it. → Test in Task 2 (backend) and Task 6 (console sends the encoded path).
- **An old or offline app.** When `/api/styles` errors or times out, nothing is hidden, and no exception reaches the UI. → Test in Task 3.
- **A design with a missing, empty or retired style name** (e.g. `style: null`, `'Coastal'`). It is left out of the counts without a crash. → Test in Task 2.
- **The vibe picked in Explore loses all its styles** after the list loads. The grid shows "All styles", and the vibe chip is gone. → Test in Task 4.
- **A user's saved default is hidden.** The Input screen starts with no style. The Profile row reads Auto. The saved value comes back when the style is shown again. → Test in Task 5.

---

### Task 1: Hidden list in settings + public `GET /api/styles`

**Files:**
- Create: `backend/data/styles.json`, `backend/routes/styles.js`
- Modify: `backend/models/AppSettings.js` (field + `DEFAULTS`), `backend/server.js` (mount next to `/api/announcements`)
- Test: `backend/test/api.test.js`

**Interfaces:**
- Produces:
  - `backend/data/styles.json`: a JSON array of the 21 names.
  - `AppSettings` field `hiddenStyles: [String]` (default `[]`), with `DEFAULTS.hiddenStyles = []`.
  - `GET /api/styles` returns `200 { hidden: string[] }`, holding only names in `styles.json`, in catalogue order. The header is `Cache-Control: no-cache`.

- [ ] **Step 1: Write the failing tests** in `api.test.js`. Stub `AppSettings.current` and restore it after each test, as in the existing paused-AI test.
  - `styles route is public and empty by default`: no token; `current` returns DEFAULTS; expect `200` and `{ hidden: [] }`.
  - `styles route keeps known names in catalogue order`: `hiddenStyles: ['Tropical', 'Nope', 'Japandi']`; expect `{ hidden: ['Japandi', 'Tropical'] }`.
- [ ] **Step 2: Run them.** Run `cd backend && npm test 2>&1 | tail -8`. Expect FAIL with 404.
- [ ] **Step 3: Implement.** In `routes/styles.js`, define `router.get('/')` as `STYLE_NAMES.filter((n) => hidden.includes(n))`.
- [ ] **Step 4: Run them.** Run `npm test 2>&1 | tail -8`. Expect all to pass.
- [ ] **Step 5: Commit** with the message "Backend: hidden styles setting and public GET /api/styles".

### Task 2: Admin styles routes

**Files:**
- Modify: `backend/routes/admin.js` (two routes), `backend/utils/admin.js` (`buildStyleRows`)
- Test: `backend/test/admin-utils.test.js`, `backend/test/admin.test.js`

**Interfaces:**
- Consumes: `STYLE_NAMES` from `../data/styles.json`; `AppSettings.current()`; `audit(req, action, targetType, targetId, summary)`.
- Produces:
  - `buildStyleRows(names: string[], groups: {_id, designs, up, down}[]) -> {name, designs, up, down}[]`. It returns every name in order, with zeros when a name has no group, and ignores groups whose `_id` isn't in `names`.
  - `GET /api/admin/styles` returns `{ styles: rows, hidden: string[] }`. `hidden` is filtered to known names, in catalogue order.
  - `PATCH /api/admin/styles/:name` takes `{ hidden: boolean }` and returns the same body as the GET.

- [ ] **Step 1: Write the failing tests.**
  - `admin-utils.test.js`, `buildStyleRows`:
    - All 21 come back, zeros included.
    - A group `{_id: null}` or `{_id: 'Coastal'}` is ignored.
    - Up and down are copied.
  - `admin.test.js`: stub `Design.aggregate`, `AppSettings.current`, `AppSettings.findByIdAndUpdate` and `AuditLog.create` the way the settings tests do.
    - GET returns 21 rows and `hidden`.
    - PATCH `/api/admin/styles/Coastal%20%2F%20Hamptons` with `{hidden:true}` sends an update with `$addToSet: { hiddenStyles: 'Coastal / Hamptons' }`, and audits `style.hide`.
    - `{hidden:false}` sends `$pull` and audits `style.show`.
    - An unknown name gives 404.
    - `{hidden:'yes'}` gives 400.
    - When 20 known names are already hidden, hiding the 21st gives 409 with `{ error: 'At least one style must stay shown' }`, and sends no update.
    - Hiding a name that is already hidden gives 200, still with one entry.
- [ ] **Step 2: Run them.** Run `npm test 2>&1 | tail -8`. Expect FAIL.
- [ ] **Step 3: Implement.**
  - The aggregate pipeline is `[{ $group: { _id: '$style', designs: { $sum: 1 }, up: { $sum: { $cond: [{ $eq: ['$rating.value', 'up'] }, 1, 0] } }, down: <same with 'down'> } }]`.
  - PATCH uses `AppSettings.findByIdAndUpdate('app', {$addToSet|$pull}, { new: true, upsert: true, setDefaultsOnInsert: true })`.
  - The last-style check counts known hidden names before writing.
  - The audit summary is the style name.
- [ ] **Step 4: Run them.** Run `npm test 2>&1 | tail -8`. Expect all to pass.
- [ ] **Step 5: Commit** with the message "Backend: admin styles list and hide/show".

### Task 3: `HiddenStyles` in the app

**Files:**
- Create: `lib/services/hidden_styles.dart`
- Modify: `lib/main.dart` (`unawaited(HiddenStyles.instance.load())` next to `refreshAnnouncements`)
- Test: `test/hidden_styles_test.dart`

**Interfaces:**
- Consumes: `GET /api/styles` (Task 1), `AppConstants.apiBaseUrl`, and `backend/data/styles.json` in the test.
- Produces:
  - `class HiddenStyles extends ChangeNotifier`
  - `static final HiddenStyles instance`
  - `bool isShown(String name)`
  - `List<String> visible(Iterable<String> names)`, which keeps order
  - `Future<void> load({http.Client? client})`, which never throws, uses a 5 s timeout, and notifies only on change
  - `@visibleForTesting void setHidden(Iterable<String> names)`, which notifies

- [ ] **Step 1: Write the failing tests.**
  - `styles.json equals StyleCatalog.all`: `jsonDecode(File('backend/data/styles.json').readAsStringSync())` equals `StyleCatalog.all`.
  - `load reads the hidden list`: a `MockClient` returns `{"hidden":["Tropical"]}`. Then `isShown('Tropical')` is false, and `visible(['Modern','Tropical'])` is `['Modern']`.
  - `load keeps everything shown on error`: a 500, a thrown `ClientException`, or bad JSON each leave `isShown('Tropical')` true, and none throws.
  - Every test resets with `setHidden(const [])` in `tearDown`.
- [ ] **Step 2: Run them.** Run `flutter test test/hidden_styles_test.dart`. Expect FAIL, because the file is missing.
- [ ] **Step 3: Implement.** Write the class and add the `main.dart` line.
- [ ] **Step 4: Run them.** Run the same command, then `flutter analyze`. Expect PASS and no issues.
- [ ] **Step 5: Commit** with the message "App: HiddenStyles loads the hidden list at start".

### Task 4: Explore and the Surprise wheel leave hidden styles out

**Files:**
- Modify: `lib/screens/explore_screen.dart`
- Test: `test/explore_vibes_test.dart`

**Interfaces:**
- Consumes: `HiddenStyles.instance` (Task 3).

- [ ] **Step 1: Write the failing tests.** Each test calls `setHidden` before `pumpWidget`, and resets it in `tearDown`.
  - `hidden style is gone from all styles, search and its vibe`: hide `Tropical`.
    - "All styles" has no Tropical card.
    - Searching "trop" shows "0 results for 'trop'".
    - The Natural & Earthy grid has 3 cards.
    - The Wabi-Sabi detail page's related row has no Tropical.
  - `a vibe with every style hidden loses its chip`: hide Farmhouse, Rustic and Cottagecore. There is no "Warm & Cosy" chip.
  - `the picked vibe falls back to All styles when emptied`: pick Warm & Cosy, then `setHidden` its 3 styles and pump. The label reads "All styles".
  - `the wheel gets only shown styles and vibes`: hide the Warm & Cosy styles, then open Surprise. The wheel's vibes leave out Warm & Cosy. Assert on what the sheet shows, following the existing wheel test's finder.
- [ ] **Step 2: Run them.** Run `flutter test test/explore_vibes_test.dart`. Expect FAIL.
- [ ] **Step 3: Implement.**
  - Wrap the `build` body in `ListenableBuilder(listenable: HiddenStyles.instance, ...)`.
  - Compute the shown styles and shown vibes (a vibe is shown when any of its `moodSuggestions` is shown).
  - The effective vibe is `_vibe` only when it's still shown.
  - Filter the grid, the search results, `related`, and the wheel's `styles`/`vibes`.
- [ ] **Step 4: Run them.** Run the same command. Expect PASS.
- [ ] **Step 5: Commit** with the message "App: Explore and Surprise skip hidden styles".

### Task 5: Input, Browse all, Home chips and Default style

**Files:**
- Modify:
  - `lib/screens/input_screen.dart` (featured row)
  - `lib/widgets/style_picker_sheet.dart` (`_filtered`)
  - `lib/screens/home_screen.dart` (`_StyleShelf`)
  - `lib/utils/default_style.dart` (`load`)
  - `lib/widgets/default_style_sheet.dart` (options)
- Test: `test/default_style_test.dart`, `test/default_style_sheet_test.dart`, `test/style_picker_preview_test.dart`, and a new `test/hidden_styles_places_test.dart` for Input and Home.

**Interfaces:**
- Consumes: `HiddenStyles.instance` (Task 3).
- Produces: `DefaultStylePreference.load()` now returns `auto` when the saved value is hidden. It doesn't write. `resolvedStyleName()` follows from it.

- [ ] **Step 1: Write the failing tests.** Each test calls `setHidden` first and resets it in `tearDown`.
  - `hidden saved default loads as Auto and is kept`:
    - Save `'Japandi'`, then hide it. `load()` gives `'Auto'` and `resolvedStyleName()` gives `''`, while SharedPreferences still holds `'Japandi'`.
    - `setHidden([])` brings `load()` back to `'Japandi'`.
  - `default style sheet leaves out hidden options`: hide Tropical; the sheet shows 6 options (Auto + 5).
  - `browse all leaves out hidden styles`: hide Tropical; the list has no "Tropical", and a search for "trop" finds nothing.
  - `input featured row leaves out hidden styles`:
    - Hide Industrial; with no mood, the featured chips are the other 4 Popular styles.
    - With mood Warm & Cosy and all its styles hidden, the chips are the shown Popular ones.
  - `home chips leave out hidden styles`: hide Japandi; the shelf shows 3 chips.
- [ ] **Step 2: Run them.** Run `flutter test test/default_style_test.dart test/default_style_sheet_test.dart test/style_picker_preview_test.dart test/hidden_styles_places_test.dart`. Expect FAIL.
- [ ] **Step 3: Implement.**
  - Each place filters through `HiddenStyles.instance.visible(...)`.
  - Input: the chosen `flow.style` is put in front only if `isShown`.
  - Widgets that build before the list loads (Home shelf, Input) wrap the filtered part in `ListenableBuilder`.
- [ ] **Step 4: Run them.** Run the same command, then the full `flutter test` and `flutter analyze`. Expect all to pass, with no issues.
- [ ] **Step 5: Commit** with the message "App: hidden styles left out of Input, Browse all, Home and Default style".

### Task 6: Console Styles page

**Files:**
- Create: `lib/admin/screens/styles_screen.dart`
- Modify:
  - `lib/admin/widgets/admin_shell.dart` (`AdminSection.styles` after `designs` in MANAGE; label 'Styles'; `Icons.palette_outlined`)
  - `lib/admin_main.dart` (`AdminSection.styles => const StylesScreen()`)
  - `lib/admin/screens/activity_screen.dart` (`'style.hide': 'Hid style'`, `'style.show': 'Showed style'`)
- Test: `test/admin/styles_screen_test.dart`, `test/admin/admin_shell_test.dart`, `test/admin/audit_actions_test.dart`

**Interfaces:**
- Consumes:
  - the Task 2 routes, through `AdminApi.get/patch`
  - `StyleCatalog.moodSuggestions` (vibe; "No vibe" for Modern)
  - `styleImageUrl(name)` (thumbnail; a plain box when null)
- Produces:
  - `int? likedPercent(int up, int down)`, which is null when there are no ratings
  - `String? mostUsed(List<Map<String, dynamic>> rows)`
  - `(String?, String?) likedExtremes(List<Map<String, dynamic>> rows)`, giving (best, worst) among rows with ≥ 3 ratings. Ties go to the earlier row in catalogue order.

- [ ] **Step 1: Write the failing tests.** Use a `MockClient` through the existing `admin_test_utils.dart`.
  - Unit tests:
    - `likedPercent(2, 1) == 67` and `likedPercent(0, 0) == null`.
    - `mostUsed` with all zeros gives `null`.
    - `likedExtremes` skips a 1-rating 100% row, and gives `(null, null)` when no row has 3 ratings.
  - Widget tests:
    - The tiles read "19 / 21" with the hidden names when 2 are hidden, and "All shown" when none are. With no row at 3 ratings, they show "Not enough ratings yet".
    - The default order is by Designs, most first. Tapping "Style" sorts A–Z.
    - Tapping "Shown · Hide" on Coastal / Hamptons opens the dialog with the exact title and body. Confirming sends PATCH `styles/Coastal%20%2F%20Hamptons` with `{hidden: true}`. Cancel sends nothing.
    - "Hidden · Show" sends PATCH `{hidden: false}` with no dialog.
    - A 409 response shows "At least one style must stay shown" in a snackbar, and the row stays Shown.
    - The count note text is shown.
  - The shell test finds a "Styles" menu item. The audit test covers the 2 new labels.
- [ ] **Step 2: Run them.** Run `flutter test test/admin`. Expect FAIL.
- [ ] **Step 3: Implement** the screen, following `ikea_cache_screen.dart`:
  - load / error / retry
  - tiles with `admin_widgets.dart`
  - a table (`admin_table.dart` if it supports header taps, otherwise plain rows)
  - hidden rows at 0.5 opacity
  - the button busy while saving, and the body replaced with the PATCH response
- [ ] **Step 4: Run them.** Run `flutter test` (all) and `flutter analyze`. Expect all to pass, with no issues.
- [ ] **Step 5: Commit** with the message "Admin: Styles page with hide/show".
