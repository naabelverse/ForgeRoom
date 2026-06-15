import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:forgeroom/utils/measurement_unit.dart';

void main() {
  // SharedPreferences' mock uses a platform channel, which needs the binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MeasurementUnit', () {
    test('exposes the expected short codes', () {
      expect(MeasurementUnit.centimetres.code, 'cm');
      expect(MeasurementUnit.metres.code, 'm');
      expect(MeasurementUnit.feet.code, 'ft');
      expect(MeasurementUnit.inches.code, 'in');
    });

    test('exposes human labels', () {
      expect(MeasurementUnit.centimetres.label, 'Centimetres');
      expect(MeasurementUnit.inches.label, 'Inches');
    });
  });

  group('MeasurementUnitPreference', () {
    test('defaults to centimetres when nothing is saved', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await MeasurementUnitPreference.load(), MeasurementUnit.centimetres);
    });

    test('round-trips every unit through save then load', () async {
      for (final unit in MeasurementUnit.values) {
        SharedPreferences.setMockInitialValues({});
        await MeasurementUnitPreference.save(unit);
        expect(await MeasurementUnitPreference.load(), unit);
      }
    });

    test('falls back to default for an unrecognized stored value', () async {
      SharedPreferences.setMockInitialValues(
        {'forge_measurement_unit': 'furlongs'},
      );
      expect(await MeasurementUnitPreference.load(), MeasurementUnit.centimetres);
    });
  });
}
