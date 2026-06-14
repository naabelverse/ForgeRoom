# Change Password Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the profile screen's "Change password" item fully functional for signed-in users via a bottom sheet (current → new → confirm), backed by a new authenticated backend endpoint.

**Architecture:** A `POST /api/auth/change-password` Express route (behind `authRequired`) verifies the current password and updates the bcrypt hash. The Flutter app adds an `AuthService.changePassword` call, a `_ChangePasswordSheet` modeled on the existing `_EditProfileSheet`, and a `hasPassword` flag on the user payload so Google-only accounts are handled gracefully. The duplicated strong-password validator is centralized in `validators.dart`.

**Tech Stack:** Flutter/Dart (frontend), Express + Mongoose + bcryptjs (backend), `flutter_test` for the one new unit test.

**Spec:** `docs/superpowers/specs/2026-06-15-change-password-design.md`

**Note on testing:** The backend has no test framework (no `test` script in `backend/package.json`); the Flutter side has one widget test. Per the spec, we do NOT introduce a backend test harness. We add one cheap Dart unit test for the centralized validator (TDD), and verify the backend endpoint with manual `curl` and the UI by walkthrough + `flutter analyze`.

---

### Task 1: Centralize `validateStrongPassword` in `validators.dart` (TDD)

**Files:**
- Test: `test/validators_test.dart` (create)
- Modify: `lib/utils/validators.dart`
- Modify: `lib/screens/register_screen.dart` (remove private `_validateStrongPassword`, point call site at shared fn)
- Modify: `lib/screens/forgot_password_screen.dart` (same)

- [ ] **Step 1: Write the failing test**

Create `test/validators_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/utils/validators.dart';

void main() {
  group('validateStrongPassword', () {
    test('rejects empty', () {
      expect(validateStrongPassword(''), 'Enter a password');
    });
    test('rejects too short', () {
      expect(validateStrongPassword('Aa1!'), 'At least 8 characters');
    });
    test('requires an uppercase letter', () {
      expect(validateStrongPassword('lowercase1!'), 'Add an uppercase letter');
    });
    test('requires a lowercase letter', () {
      expect(validateStrongPassword('UPPERCASE1!'), 'Add a lowercase letter');
    });
    test('requires a number', () {
      expect(validateStrongPassword('NoNumber!'), 'Add a number');
    });
    test('requires a special character', () {
      expect(validateStrongPassword('NoSpecial1'), 'Add a special character');
    });
    test('accepts a strong password', () {
      expect(validateStrongPassword('Str0ng!Pass'), isNull);
    });
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/validators_test.dart`
Expected: FAIL — compile error, `validateStrongPassword` is not defined in `validators.dart`.

- [ ] **Step 3: Add the shared validator**

Append to `lib/utils/validators.dart`:

```dart
/// The single source of truth for new-password strength validation. Shared by
/// the registration form, the forgot-password reset step, and the
/// change-password sheet so the rules and inline error messages stay in sync.
String? validateStrongPassword(String? v) {
  final value = v ?? '';
  if (value.isEmpty) return 'Enter a password';
  if (value.length < 8) return 'At least 8 characters';
  if (!RegExp(r'[A-Z]').hasMatch(value)) return 'Add an uppercase letter';
  if (!RegExp(r'[a-z]').hasMatch(value)) return 'Add a lowercase letter';
  if (!RegExp(r'\d').hasMatch(value)) return 'Add a number';
  if (!RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
    return 'Add a special character';
  }
  return null;
}
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `flutter test test/validators_test.dart`
Expected: PASS (7 tests).

- [ ] **Step 5: Point the two existing call sites at the shared function**

In `lib/screens/register_screen.dart`:
- Ensure `import '../utils/validators.dart';` is present (it already imports validators for `validateFullName`/`nameInputFormatters` — confirm).
- Delete the private top-level `String? _validateStrongPassword(String? v) { ... }` function (around line 486).
- Change the field's `validator: _validateStrongPassword,` (around line 388) to `validator: validateStrongPassword,`.

In `lib/screens/forgot_password_screen.dart`:
- Add `import '../utils/validators.dart';` if not present.
- Delete the private top-level `String? _validateStrongPassword(String? v) { ... }` (around line 616).
- Change `validator: _validateStrongPassword,` (in `_buildPasswordStep`, around line 506) to `validator: validateStrongPassword,`.
- Leave the local `_validateEmail` function as-is (out of scope).

- [ ] **Step 6: Analyze**

Run: `flutter analyze lib/utils/validators.dart lib/screens/register_screen.dart lib/screens/forgot_password_screen.dart`
Expected: No issues (no "unused element" warnings for the deleted private functions).

- [ ] **Step 7: Commit**

```bash
git add test/validators_test.dart lib/utils/validators.dart lib/screens/register_screen.dart lib/screens/forgot_password_screen.dart
git commit -m "Centralize strong-password validator in validators.dart"
```

---

### Task 2: Backend — `hasPassword` flag + change-password endpoint

**Files:**
- Modify: `backend/models/User.js` (`toJSON`)
- Modify: `backend/routes/auth.js` (new route)

- [ ] **Step 1: Add `hasPassword` to the user payload**

In `backend/models/User.js`, replace the `toJSON` method:

```js
userSchema.methods.toJSON = function () {
  const obj = this.toObject();
  obj.hasPassword = !!this.passwordHash;
  delete obj.passwordHash;
  delete obj.__v;
  return obj;
};
```

- [ ] **Step 2: Add the change-password route**

In `backend/routes/auth.js`, add this route immediately after the `PATCH /me`
handler and before `module.exports = router;`:

```js
router.post('/change-password', authRequired, async (req, res, next) => {
  try {
    const { currentPassword, newPassword } = req.body || {};
    if (
      typeof currentPassword !== 'string' ||
      typeof newPassword !== 'string' ||
      !currentPassword ||
      !newPassword
    ) {
      return res
        .status(400)
        .json({ error: 'currentPassword and newPassword are required' });
    }
    if (newPassword.length < 8) {
      return res
        .status(400)
        .json({ error: 'Password must be at least 8 characters' });
    }

    const user = await User.findById(req.userId);
    if (!user) return res.status(404).json({ error: 'User not found' });

    if (!user.passwordHash) {
      return res.status(400).json({
        error: 'This account signs in with Google and has no password to change.',
      });
    }

    const ok = await user.verifyPassword(currentPassword);
    if (!ok) {
      return res.status(401).json({ error: 'Current password is incorrect.' });
    }

    if (newPassword === currentPassword) {
      return res.status(400).json({
        error: 'New password must be different from your current one.',
      });
    }

    user.passwordHash = await User.hashPassword(newPassword);
    await user.save();
    res.json({ ok: true });
  } catch (err) {
    next(err);
  }
});
```

- [ ] **Step 3: Manually verify the endpoint**

Start the backend (from `backend/`): `npm run dev` (requires MongoDB running; the
repo has a `.mongo-data` dir, so a local mongod is expected).

Register a throwaway user and capture the token:

```bash
TOKEN=$(curl -s -X POST http://localhost:3000/api/auth/register \
  -H 'Content-Type: application/json' \
  -d '{"name":"Test User","email":"cpwtest@example.com","password":"Original1!"}' \
  | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
echo "$TOKEN"
```

Confirm each case:

```bash
# Wrong current password -> 401 "Current password is incorrect."
curl -s -o /dev/null -w "%{http_code}\n" -X POST http://localhost:3000/api/auth/change-password \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"currentPassword":"WrongPass1!","newPassword":"Updated1!"}'   # expect 401

# Too-short new password -> 400
curl -s -o /dev/null -w "%{http_code}\n" -X POST http://localhost:3000/api/auth/change-password \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"currentPassword":"Original1!","newPassword":"short"}'        # expect 400

# Success -> 200 {"ok":true}
curl -s -X POST http://localhost:3000/api/auth/change-password \
  -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"currentPassword":"Original1!","newPassword":"Updated1!"}'    # expect {"ok":true}

# New password now works on login
curl -s -o /dev/null -w "%{http_code}\n" -X POST http://localhost:3000/api/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"email":"cpwtest@example.com","password":"Updated1!"}'        # expect 200
```

Expected: `401`, `400`, `{"ok":true}`, `200` respectively. Also confirm the login
response body contains `"hasPassword":true` and NOT `passwordHash`.

- [ ] **Step 4: Commit**

```bash
git add backend/models/User.js backend/routes/auth.js
git commit -m "Add authenticated change-password endpoint and hasPassword flag"
```

---

### Task 3: Frontend — model, service, notifier

**Files:**
- Modify: `lib/models/user.dart`
- Modify: `lib/services/auth_service.dart`
- Modify: `lib/providers/auth_notifier.dart`

- [ ] **Step 1: Add `hasPassword` to `AppUser`**

In `lib/models/user.dart`:

Add the field after `googleId`:

```dart
  /// Whether this account has a password set (false for Google-only accounts).
  /// Drives whether "Change password" is available in the profile.
  final bool hasPassword;
```

Add to the constructor (after `this.googleId,`):

```dart
    this.hasPassword = true,
```

In `fromJson`, add to the returned `AppUser(...)` (the `google` local is already
computed above it):

```dart
      hasPassword:
          json['hasPassword'] as bool? ?? (google == null || google.isEmpty),
```

In `toJson()` (so cached sessions keep the flag), add:

```dart
        'hasPassword': hasPassword,
```

- [ ] **Step 2: Add `changePassword` to `AuthService`**

In `lib/services/auth_service.dart`, add after the `resetPassword` method:

```dart
  /// Changes the signed-in user's password. Requires the current password for
  /// verification; the server rejects Google-only accounts and wrong current
  /// passwords with a descriptive [AuthException].
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_token == null) {
      throw AuthException('You must be signed in to change your password.');
    }
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/auth/change-password'),
      headers: authHeaders(),
      body: jsonEncode({
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );
    final body = _decodeBody(res);
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    throw AuthException(
        body['error']?.toString() ?? 'Could not change password.');
  }
```

- [ ] **Step 3: Add `changePassword` to `AuthNotifier`**

In `lib/providers/auth_notifier.dart`, add after `resetPassword`:

```dart
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await service.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }
```

- [ ] **Step 4: Analyze**

Run: `flutter analyze lib/models/user.dart lib/services/auth_service.dart lib/providers/auth_notifier.dart`
Expected: No issues.

- [ ] **Step 5: Commit**

```bash
git add lib/models/user.dart lib/services/auth_service.dart lib/providers/auth_notifier.dart
git commit -m "Add changePassword to auth service/notifier and hasPassword to user model"
```

---

### Task 4: Frontend — `_ChangePasswordSheet` + menu wiring

**Files:**
- Modify: `lib/screens/profile_screen.dart`

- [ ] **Step 1: Confirm the shared validator import**

At the top of `lib/screens/profile_screen.dart`, confirm
`import '../utils/validators.dart';` is present (it is — used by `validateFullName`).

- [ ] **Step 2: Wire the menu item**

Replace the "Change password" `_MenuItem` (currently `onTap: () => _comingSoon(context, 'Change password')`) with a call to a new `_changePassword` handler. The `build` method already has `final user = auth.service.currentUser;`. Change the item to:

```dart
                  _MenuItem(
                    icon: Icons.lock_outline_rounded,
                    label: 'Change password',
                    onTap: () => _changePassword(
                      context,
                      user?.hasPassword ?? true,
                    ),
                  ),
```

- [ ] **Step 3: Add the `_changePassword` handler**

In the `ProfileScreen` class, add next to `_editProfile` / `_comingSoon`:

```dart
  Future<void> _changePassword(BuildContext context, bool hasPassword) async {
    // Google-only accounts have no password to change.
    if (!hasPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ForgeColors.forgeBlack,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            "Your account uses Google sign-in — there's no password to change.",
            style: GoogleFonts.inter(
              color: ForgeColors.forgeCream,
              fontSize: 13,
            ),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const _ChangePasswordSheet(),
    );
  }
```

- [ ] **Step 4: Add the `_ChangePasswordSheet` and `_PasswordField` widgets**

Append to `lib/screens/profile_screen.dart` (top-level, e.g. after
`_EditProfileSheetState`). It reuses the existing `_SaveButton` widget already
defined in this file:

```dart
/// Bottom sheet that lets a signed-in email/password user change their password.
/// Requires the current password (verified server-side), a strong new password,
/// and a matching confirmation. Mirrors [_EditProfileSheet]'s look and feel.
class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _showCurrent = false;
  bool _showNext = false;
  bool _showConfirm = false;
  bool _saving = false;

  // Inline errors shown under each field; null means valid/untouched.
  String? _currentError;
  String? _nextError;
  String? _confirmError;

  @override
  void initState() {
    super.initState();
    _current.addListener(_revalidate);
    _next.addListener(_revalidate);
    _confirm.addListener(_revalidate);
  }

  void _revalidate() => setState(() {});

  @override
  void dispose() {
    _current.removeListener(_revalidate);
    _next.removeListener(_revalidate);
    _confirm.removeListener(_revalidate);
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateConfirm(String value) {
    if (value.isEmpty) return 'Re-enter your new password';
    if (value != _next.text) return 'Passwords do not match';
    return null;
  }

  /// Whether "Update" should be enabled: not already saving, all three fields
  /// individually valid, and the new password differs from the current one.
  bool get _canSave {
    if (_saving) return false;
    if (_current.text.isEmpty) return false;
    if (validateStrongPassword(_next.text) != null) return false;
    if (_validateConfirm(_confirm.text) != null) return false;
    if (_next.text == _current.text) return false;
    return true;
  }

  Future<void> _save() async {
    // Compute inline errors so a stale/disabled tap still explains itself.
    final currentErr =
        _current.text.isEmpty ? 'Enter your current password' : null;
    final nextErr = validateStrongPassword(_next.text) ??
        (_next.text == _current.text
            ? 'Choose a password different from your current one'
            : null);
    final confirmErr = _validateConfirm(_confirm.text);
    if (currentErr != null || nextErr != null || confirmErr != null) {
      setState(() {
        _currentError = currentErr;
        _nextError = nextErr;
        _confirmError = confirmErr;
      });
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _currentError = null;
      _nextError = null;
      _confirmError = null;
    });
    try {
      await context.read<AuthNotifier>().changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      navigator.pop();
      messenger.showSnackBar(_snack('Password updated'));
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        // Surface a wrong-current-password error on the relevant field;
        // everything else goes on the new-password field.
        final msg = e.message;
        if (msg.toLowerCase().contains('current password')) {
          _currentError = msg;
        } else {
          _nextError = msg;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        _snack('Something went wrong. Please try again.', isError: true),
      );
    }
  }

  SnackBar _snack(String message, {bool isError = false}) {
    return SnackBar(
      backgroundColor:
          isError ? ForgeColors.forgeError : ForgeColors.forgeBlack,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Text(
        message,
        style: GoogleFonts.inter(color: ForgeColors.forgeCream, fontSize: 13),
      ),
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: ForgeColors.forgeBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.lock_outline_rounded,
                    color: ForgeColors.forgeRust,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Change password',
                    style: GoogleFonts.dmSerifDisplay(
                      color: ForgeColors.forgeBlack,
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _PasswordField(
              label: 'CURRENT PASSWORD',
              controller: _current,
              obscure: !_showCurrent,
              onToggle: () => setState(() => _showCurrent = !_showCurrent),
              enabled: !_saving,
              error: _currentError,
              autofocus: true,
            ),
            const SizedBox(height: 16),
            _PasswordField(
              label: 'NEW PASSWORD',
              controller: _next,
              obscure: !_showNext,
              onToggle: () => setState(() => _showNext = !_showNext),
              enabled: !_saving,
              error: _nextError,
            ),
            const SizedBox(height: 16),
            _PasswordField(
              label: 'CONFIRM NEW PASSWORD',
              controller: _confirm,
              obscure: !_showConfirm,
              onToggle: () => setState(() => _showConfirm = !_showConfirm),
              enabled: !_saving,
              error: _confirmError,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _saving ? null : () => Navigator.pop(context),
                      child: Container(
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: ForgeColors.forgeSurface,
                          border: Border.all(
                            color: ForgeColors.forgeBorder,
                            width: 1.4,
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.inter(
                            color: _saving
                                ? ForgeColors.forgeBorder
                                : ForgeColors.forgeSlate,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SaveButton(
                    enabled: _canSave,
                    saving: _saving,
                    onTap: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A labelled, obscured password input with a show/hide eye toggle and an
/// optional inline error — used three times in [_ChangePasswordSheet].
class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.label,
    required this.controller,
    required this.obscure,
    required this.onToggle,
    required this.enabled,
    this.error,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggle;
  final bool enabled;
  final String? error;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          enabled: enabled,
          obscureText: obscure,
          autofocus: autofocus,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          style: GoogleFonts.inter(
            fontSize: 15,
            color: ForgeColors.forgeBlack,
          ),
          decoration: InputDecoration(
            hintText: '••••••••',
            hintStyle: GoogleFonts.inter(
              color: ForgeColors.forgeSlate,
              fontSize: 15,
            ),
            errorText: error,
            errorStyle: GoogleFonts.inter(
              color: ForgeColors.forgeError,
              fontSize: 12,
            ),
            prefixIcon: const Icon(
              Icons.lock_outline_rounded,
              color: ForgeColors.forgeSlate,
              size: 19,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 44,
            ),
            suffixIcon: IconButton(
              icon: Icon(
                obscure ? Icons.visibility : Icons.visibility_off,
                color: ForgeColors.forgeSlate,
                size: 19,
              ),
              onPressed: enabled ? onToggle : null,
            ),
            filled: true,
            fillColor: ForgeColors.forgeSurface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ForgeColors.forgeBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ForgeColors.forgeBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: ForgeColors.forgeAmber, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: ForgeColors.forgeError, width: 1.2),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: ForgeColors.forgeError, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
```

- [ ] **Step 5: Analyze**

Run: `flutter analyze lib/screens/profile_screen.dart`
Expected: No issues.

- [ ] **Step 6: Manual UI walkthrough**

With the backend running and a test email/password account signed in:
1. Profile → Account & Security → Change password opens the sheet.
2. "Update" is disabled until current is non-empty, new is strong, confirm matches, and new ≠ current.
3. Wrong current password → inline error under "CURRENT PASSWORD".
4. Valid change → sheet closes, "Password updated" snackbar; re-login with the new password works.
5. (If a Google account is available) the menu item shows the friendly "uses Google sign-in" snackbar instead of opening the sheet.

- [ ] **Step 7: Commit**

```bash
git add lib/screens/profile_screen.dart
git commit -m "Add change-password bottom sheet and wire profile menu item"
```

---

## Self-Review

**Spec coverage:**
- Backend endpoint + guards → Task 2 ✓
- `hasPassword` in `toJSON` → Task 2 ✓
- `AuthService.changePassword` → Task 3 ✓
- `AuthNotifier.changePassword` → Task 3 ✓
- `AppUser.hasPassword` + fallback → Task 3 ✓
- `_ChangePasswordSheet` (3 fields, toggles, validation, save button, snackbar, inline server error) → Task 4 ✓
- Menu wiring incl. Google-only friendly message → Task 4 ✓
- Validator centralization → Task 1 ✓
- Verification (curl + walkthrough + analyze) → Tasks 2 & 4 ✓

**Type consistency:** `changePassword({currentPassword, newPassword})` named identically across service, notifier, and call site. `hasPassword` bool used consistently in model, payload, and menu wiring. `_SaveButton(enabled, saving, onTap)` matches the existing widget's constructor. `_snack({isError})` mirrors `_EditProfileSheetState._snack`.

**Placeholder scan:** No TBD/TODO; every code step contains complete code; commands have expected output.
