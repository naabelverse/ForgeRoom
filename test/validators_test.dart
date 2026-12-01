import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/utils/validators.dart';

void main() {
  group('validateFullName', () {
    test('accepts real Malaysian and international names', () {
      for (final name in [
        'Aina Rahman',
        'Muhammad bin Ali',
        'Siti Nur binti Abdullah',
        "Nur'aina Zahra",
        'Ravi a/l Kumar',
        'Mary-Jane Tan',
        'Dr. Lim Wei',
        'José Muñoz',
        '  Aina   Rahman  ',
      ]) {
        expect(validateFullName(name), isNull, reason: name);
      }
    });
    test('rejects empty, single-word, digits and over-long names', () {
      expect(validateFullName('   '), 'Enter your name');
      expect(validateFullName('Aina'), 'Enter your first and last name');
      expect(validateFullName('Aina 123'), 'Enter your first and last name');
      expect(validateFullName("Aina '"), 'Enter your first and last name');
      expect(validateFullName('Aina ${'a' * 80}'), 'Name must be 80 characters or fewer');
    });
    test('the input filter keeps name punctuation and drops digits', () {
      final out = nameInputFormatters.single.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: "Nur'aina a/l-Kumar José 42!"),
      );
      expect(out.text, "Nur'aina a/l-Kumar José ");
    });
  });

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
