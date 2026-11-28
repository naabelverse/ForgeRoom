import 'package:flutter/services.dart';

/// Restricts name input to letters and spaces. Shared by the sign-up form and
/// the Edit Profile sheet so typing behaves identically in both places.
final List<TextInputFormatter> nameInputFormatters = <TextInputFormatter>[
  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z ]')),
];

/// The single source of truth for display-name validation. Used by both the
/// registration form and Edit Profile so the rules and inline error messages
/// stay in sync. Requires a letters-only first and last name, each capitalized.
String? validateFullName(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Enter your name';
  final collapsed = value.replaceAll(RegExp(r' +'), ' ');
  if (!RegExp(r'^[A-Za-z]+( [A-Za-z]+)+$').hasMatch(collapsed)) {
    return 'Enter first and last name, letters only';
  }
  for (final word in collapsed.split(' ')) {
    final first = word[0];
    final rest = word.substring(1);
    if (first != first.toUpperCase() || rest != rest.toLowerCase()) {
      return 'Capitalize each word (e.g. "John Doe")';
    }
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
