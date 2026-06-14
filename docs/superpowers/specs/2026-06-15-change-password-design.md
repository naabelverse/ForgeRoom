# Change Password — Design Spec

**Date:** 2026-06-15
**Status:** Approved (design)

## Problem

The profile screen's *Account & Security → Change password* item currently shows a
"coming soon" snackbar (`_comingSoon`). The app already has a working
forgot-password flow (email → OTP → reset) for users who are *locked out*. We now
need an in-app **change password** for users who are **signed in** and know their
current password.

## Key distinction

Forgot-password proves identity via an email OTP because the user is *not*
authenticated. Change-password runs for an **already-authenticated** user, so the
correct, secure pattern is:

```
current password → new password → confirm new password
```

sent over an authenticated (Bearer token) request. No email/OTP round-trip.

## Architecture

### Backend — `backend/routes/auth.js`

New route `POST /api/auth/change-password`, behind the existing `authRequired`
middleware (mirrors `PATCH /me`).

Body: `{ currentPassword, newPassword }`

Guards, in order:
1. Both fields present and strings; `newPassword.length >= 8` (parity with
   `reset-password`).
2. Load `user = await User.findById(req.userId)`; `404` if missing.
3. `!user.passwordHash` (Google-only account) → `400`
   "This account signs in with Google and has no password to change."
4. `await user.verifyPassword(currentPassword)` is false → `401`
   "Current password is incorrect."
5. `newPassword === currentPassword` → `400`
   "New password must be different from your current one."

On success: `user.passwordHash = await User.hashPassword(newPassword)`, `save()`,
respond `{ ok: true }`. The existing JWT remains valid — no forced re-login.

### Backend — `backend/models/User.js`

Add a derived field to `toJSON()`:

```js
obj.hasPassword = !!this.passwordHash;
```

`passwordHash` is still deleted from the output. This is additive and lets the
client know definitively whether an account has a password — correctly covering
the edge case of an email/password account that later linked Google (has both a
`passwordHash` and a `googleId`), where `isGoogleUser` alone would be misleading.

### Frontend — `lib/services/auth_service.dart`

```dart
Future<void> changePassword({
  required String currentPassword,
  required String newPassword,
}) async { ... }
```

Authenticated POST to `/api/auth/change-password` using `authHeaders()`. Throws
`AuthException(body['error'])` on non-2xx; returns on success. Shape mirrors
`resetPassword`.

### Frontend — `lib/providers/auth_notifier.dart`

Thin passthrough `changePassword(...)`. No `notifyListeners()` — no observed UI
state changes as a result.

### Frontend — `lib/models/user.dart`

Add `final bool hasPassword;`. In `fromJson`:

```dart
hasPassword: json['hasPassword'] as bool? ?? (google == null || google.isEmpty),
```

The fallback keeps stale cached sessions (saved before this field existed)
behaving sensibly: email accounts (no `googleId`) → has a password; Google
accounts → not. Real value arrives on next login or `/me` fetch.

### Frontend — `lib/screens/profile_screen.dart`

**`_ChangePasswordSheet`** — a new `StatefulWidget` modeled closely on the
existing `_EditProfileSheet`:
- Drag handle + header row with a lock icon and "Change password" title.
- Three obscured `TextField`s — *Current password*, *New password*, *Confirm new
  password* — each with a show/hide eye toggle, using the same `NAME`-style caps
  labels and field decoration already in the sheet.
- Inline validation:
  - current: non-empty
  - new: shared `validateStrongPassword`
  - confirm: must equal new
  - new must differ from current (friendly client-side check)
- "Update" button reuses the `_SaveButton` look: disabled until the form is
  valid, spinner while the request is in flight.
- Success → `Navigator.pop` + "Password updated" snackbar (existing `_snack`
  style).
- Server errors (e.g. "Current password is incorrect") shown inline within the
  sheet so the user can correct and retry without it closing.

**Menu wiring** — replace the `_comingSoon(context, 'Change password')` call on
the *Change password* `_MenuItem`:
- If `!(user?.hasPassword ?? true)` → friendly snackbar: "Your account uses
  Google sign-in — there's no password to change."
- Otherwise open `_ChangePasswordSheet` via `showModalBottomSheet`
  (`isScrollControlled: true`), matching how `_editProfile` is presented.

### Refactor (targeted)

`validateStrongPassword` (8+, uppercase, lowercase, digit, special char) is
currently **duplicated** as a private top-level `_validateStrongPassword` in both
`register_screen.dart` and `forgot_password_screen.dart`. Move it into
`lib/utils/validators.dart` as a public `validateStrongPassword` — the file is
already the stated "single source of truth" for shared validation
(`validateFullName`) — and point all three call sites (register, forgot-password,
change-password sheet) at it.

## Data flow

```
_ChangePasswordSheet
  → AuthNotifier.changePassword(current, new)
    → AuthService.changePassword(...)            [POST /api/auth/change-password, Bearer]
      → authRequired → route handler
        → User.verifyPassword(current)
        → User.hashPassword(new) → user.save()
      ← { ok: true }
  ← pop sheet + success snackbar
```

## Error handling

| Condition                         | Where        | Surfaced as |
|-----------------------------------|--------------|-------------|
| Empty / weak new password         | client       | inline field error |
| Confirm != new                    | client       | inline field error |
| New == current                    | client + API | inline field error / sheet error |
| Wrong current password            | API (401)    | sheet error: "Current password is incorrect." |
| Google-only account               | API (400) + menu pre-check | friendly snackbar / sheet error |
| Network / unknown                 | client       | "Something went wrong. Please try again." |

## Verification

No backend test framework exists in this project (no `test` script in
`backend/package.json`; the Flutter side has a single widget test). Introducing
one is out of scope. Verification will be:
- Manual endpoint checks against the running backend (curl / the app) for: wrong
  current password (401), Google-only account (400), success path (200), and
  weak/short new password (400).
- Manual UI walkthrough of the sheet: validation states, success snackbar,
  wrong-password inline error, Google-account friendly message.
- `flutter analyze` clean; backend starts without errors.

## Out of scope (YAGNI)

- Letting Google-only users *set* a first password.
- Rotating/invalidating the JWT or other sessions on password change.
- Rate-limiting the change-password endpoint beyond app defaults.
- Email notification on password change.
