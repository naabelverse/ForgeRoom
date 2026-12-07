# Admin round 3 · PR A Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** CSV export for Payments and Support, and an "AI designs are paused" item on the Overview.

**Architecture:** Two new builders in the existing `EXPORTS` map (`backend/routes/admin.js`) behind the existing `/export/:kind` route, plus the existing `ExportButton` on two page headers. One new optional input to `buildAttention` (`backend/utils/admin.js`), passed only by `/stats`, plus one action mapping in the Flutter Overview.

**Tech Stack:** Node/Express + Mongoose (`node --test`), Flutter web admin (`flutter test`).

**Spec:** `docs/superpowers/specs/2026-12-08-admin-round-3-design.md` (section PR A)

## Global Constraints

- No user-app changes; admin console and backend only.
- No AI tokens and no production writes in tests (Mongoose methods are stubbed, as the existing tests do).
- Copy is fixed by the spec: "AI designs are paused", "Users can't start new designs.", `Message shown: "<msg>"`, meta "Settings", action "Open Settings".
- Branch `admin-round-3a` from `main`; one PR.

## Review Focus

- A payment or message whose owner account was deleted (`userId` null): its row must still export, with an empty user and email, not crash. → Task 1 test.
- A support message with no replies: `replies` 0, `lastReply` empty. → Task 1 test.
- A payment with an empty `payerBankName` string: `paidVia` falls back to the source label (same as `_paidVia` in `payments_screen.dart`). → Task 1 test.
- Paused with OpenAI credits out: the critical item still sorts first, and the banner shows it rather than the pause. → Task 2 test (sort order).
- The hourly alert check never sees the pause, so pausing sends no email. → Task 2 test.

---

### Task 1: Payments and Support CSV exports

**Files:**
- Modify: `backend/routes/admin.js` (the `EXPORTS` map near line 760 and its route comment)
- Modify: `lib/admin/screens/payments_screen.dart:36`, `lib/admin/screens/support_screen.dart:94`
- Test: `backend/test/admin.test.js` (next to the "CSV export" tests), `test/admin/payments_screen_test.dart`, `test/admin/support_screen_test.dart`

**Interfaces:**
- Consumes: `who(u)`, `OWNER`, `toCsv`, `SUPPORT_TOPICS` (export it from `utils/admin.js` if not already exported).
- Produces: export kinds `payments` and `support`.

- [ ] **Step 1: Write failing backend tests.** Stub `Payment.find` and `SupportMessage.find` with the chain `populate → sort → lean` (as the feedback test does).
  - `payments export lists every payment with Paid via`: rows `{orderNumber:'FR1', amount:'9.90', status:'paid', source:'fpx', payerBankName:'Maybank', userId:{name:'Aina',email:'a@x.co'}, periodStart, periodEnd, carryOver:2, createdAt}` and `{orderNumber:'AD1', amount:'0.00', status:'paid', source:'admin', payerBankName:'', userId:null, ...}`. Assert header `order,user,email,amount,status,paidVia,periodStart,periodEnd,carryOver,created`; line 1 contains `,Maybank,`; line 2 starts `AD1,,,` and contains `,Admin grant,`.
  - `support export lists topic labels, status and replies`: rows `{topic:'bug', message:'Crash', resolvedAt:null, emailed:true, replies:[], userId:{...}}` and `{topic:'idea', resolvedAt:date, emailed:false, replies:[{text:'ok', sentAt:date}], userId:null}`. Assert header `topic,message,user,email,status,replies,lastReply,emailed,created`; line 1 has `Bug,Crash,` … `,open,0,,yes,`; line 2 has `Suggestion,` … `,resolved,1,<iso>,no,`.
- [ ] **Step 2: Run** `cd backend && node --test test/admin.test.js`. Expected: the two new tests FAIL with 404 ("Unknown export kind").
- [ ] **Step 3: Implement** `EXPORTS.payments` and `EXPORTS.support`: `find({}).populate(...OWNER).sort({ createdAt: -1 }).lean()`. `paidVia` = non-empty `payerBankName`, else `{admin:'Admin grant', fpx:'FPX', direct_debit:'Direct debit'}[source]`. `topic` = `SUPPORT_TOPICS[topic] || topic`; `status` = `resolvedAt ? 'resolved' : 'open'`; `lastReply` = last reply's `sentAt` or `''`. Update the route comment to list all five kinds.
- [ ] **Step 4: Run** the backend tests. Expected: all PASS.
- [ ] **Step 5: Flutter.** Add the test `Payments header has a CSV export button` (`find.byType(ExportButton)` finds one) to both screen tests and watch it fail. Then change the headers to `actions: [ExportButton('payments')]` and `[ExportButton('support')]`. Run `flutter test test/admin/payments_screen_test.dart test/admin/support_screen_test.dart`. Expected: PASS.
- [ ] **Step 6: Commit** `Admin: CSV export for Payments and Support`.

### Task 2: "AI designs are paused" Overview item

**Files:**
- Modify: `backend/utils/admin.js` (`buildAttention`), `backend/routes/admin.js` (`/stats`)
- Modify: `lib/admin/screens/overview_screen.dart:13` (`sectionForAction`)
- Test: `backend/test/admin-utils.test.js`, `backend/test/alerts.test.js`, `test/admin/overview_screen_test.dart`

**Interfaces:**
- Produces: `buildAttention({ ..., aiPaused = false, pauseMessage = '' })`; item `{level:'warning', kind:'system', key:'paused', title:'AI designs are paused', body, meta:'Settings', action:'Open Settings'}`.

- [ ] **Step 1: Write failing tests.**
  - `buildAttention adds a paused item with the message shown`: with `aiPaused:true, pauseMessage:'Back at 9pm'`, the item with key `paused` has the title above and body `Users can't start new designs. Message shown: "Back at 9pm"`. With `aiPaused:true` and no message, body `Users can't start new designs.` With `aiPaused:false`, no `paused` item.
  - `paused sorts after a critical item`: with `aiPaused:true, openaiCreditsOut:true`, item 0 has key `openai`.
  - In alerts.test.js, `checkAlerts ignores the AI pause`: AppSettings stub with `aiPaused:true` and nothing else wrong; expect `sent` to be empty and no email.
  - Flutter `sectionForAction maps Open Settings to Settings`: `expect(sectionForAction('Open Settings'), AdminSection.settings)`.
- [ ] **Step 2: Run** `cd backend && node --test test/admin-utils.test.js test/alerts.test.js` and `flutter test test/admin/overview_screen_test.dart`. Expected: the new buildAttention and Flutter tests FAIL; the alerts test may already pass (it pins the behaviour).
- [ ] **Step 3: Implement.** Push the item right after the IKEA check, before the final sort. In `/stats`, add `AppSettings.current()` to the existing `Promise.all` and pass `aiPaused: settings.aiPaused, pauseMessage: settings.pauseMessage`. Do not change `utils/alerts.js`. In `sectionForAction`, add `'Open Settings' => AdminSection.settings`.
- [ ] **Step 4: Run** the full suites: `cd backend && npm test`, `flutter test`, `flutter analyze`. Expected: all PASS, analyze clean.
- [ ] **Step 5: Commit** `Overview: show when AI designs are paused`.

### Task 3: PR, deploy, live check

- [ ] **Step 1:** Push, then open the PR (with the user's OK). Merge with `gh api -X PUT repos/naabelverse/ForgeRoom/pulls/N/merge -f merge_method=merge`.
- [ ] **Step 2:** Deploy the backend (`railway up --service backend --ci` from PowerShell in `C:\Users\naabe\forgeroom\backend`), then the admin build per the forgeroom-deployment notes (check main.dart.js and compare md5s).
- [ ] **Step 3:** Live check, GET only, with a signed token: `/export/payments` and `/export/support` return 200 text/csv with the headers above; `/stats` has no `paused` item (AI is on); screenshot both page headers with the export button. Delete session.json afterwards.
