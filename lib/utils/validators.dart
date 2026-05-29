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
