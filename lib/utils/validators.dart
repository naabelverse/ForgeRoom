import 'package:flutter/services.dart';

/// Restricts name input to letters (any script), spaces and the punctuation
/// real names use: ' ’ - / . (e.g. "Nur'aina", "Ravi a/l Kumar"). Shared by the
/// sign-up form and the Edit Profile sheet so typing behaves the same in both.
final List<TextInputFormatter> nameInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r"[\p{L}\p{M} '’./-]", unicode: true)),
];

/// The server's limit on a display name (PATCH /api/auth/me).
const maxNameLength = 80;

/// The single source of truth for display-name validation. Used by both the
/// registration form and Edit Profile so the rules and inline error messages
/// stay in sync. Needs at least two words, each starting with a letter; case is
/// the user's choice ("Muhammad bin Ali" is a valid name).
String? validateFullName(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Enter your name';
  final collapsed = value.replaceAll(RegExp(r' +'), ' ');
  if (collapsed.length > maxNameLength) {
    return 'Name must be $maxNameLength characters or fewer';
  }
  const word = r"\p{L}[\p{L}\p{M}'’./-]*";
  if (!RegExp('^$word( $word)+\$', unicode: true).hasMatch(collapsed)) {
    return 'Enter your first and last name';
  }
  return null;
}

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

String? validateEmail(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Enter your email';
  final ok = RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$').hasMatch(value);
  return ok ? null : 'Enter a valid email (e.g. name@example.com)';
}
