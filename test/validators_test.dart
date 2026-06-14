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
