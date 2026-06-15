import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:forgeroom/models/design_report.dart';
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

  group('MeasurementUnit metre conversions', () {
    test('metres is the identity unit', () {
      expect(MeasurementUnit.metres.fromMetres(4.0), 4.0);
      expect(MeasurementUnit.metres.toMetres(4.0), 4.0);
    });

    test('centimetres scale by 100', () {
      expect(MeasurementUnit.centimetres.fromMetres(4.0), 400.0);
      expect(MeasurementUnit.centimetres.toMetres(280.0), closeTo(2.8, 1e-9));
    });

    test('feet convert and round-trip back to the same metres', () {
      expect(MeasurementUnit.feet.fromMetres(4.0), closeTo(13.1234, 0.001));
      final ft = MeasurementUnit.feet.fromMetres(4.0);
      expect(MeasurementUnit.feet.toMetres(ft), closeTo(4.0, 1e-9));
    });

    test('inches convert and round-trip back to the same metres', () {
      expect(MeasurementUnit.inches.fromMetres(2.8), closeTo(110.236, 0.01));
      final inch = MeasurementUnit.inches.fromMetres(2.8);
      expect(MeasurementUnit.inches.toMetres(inch), closeTo(2.8, 1e-9));
    });
  });

  // The report is always standardized to metres: whatever unit the user enters
  // on the input screen is converted to metres (via MeasurementUnit.toMetres)
  // before a RoomDimensions is built, and RoomDimensions.metresLabel prints it
  // in metres rounded to 2 decimals.
  group('report dimensions are standardized to metres', () {
    test('feet input produces a metres report label', () {
      // User typed 13.12 / 9.84 / 9.19 ft on the input screen.
      final dims = RoomDimensions(
        lengthM: MeasurementUnit.feet.toMetres(13.12),
        widthM: MeasurementUnit.feet.toMetres(9.84),
        heightM: MeasurementUnit.feet.toMetres(9.19),
      );
      expect(dims.metresLabel, '4.00m x 3.00m x 2.80m');
    });

    test('centimetre input produces a metres report label', () {
      // User typed 400 / 300 / 280 cm on the input screen.
      final dims = RoomDimensions(
        lengthM: MeasurementUnit.centimetres.toMetres(400),
        widthM: MeasurementUnit.centimetres.toMetres(300),
        heightM: MeasurementUnit.centimetres.toMetres(280),
      );
      expect(dims.metresLabel, '4.00m x 3.00m x 2.80m');
    });
  });
}
