import 'package:shared_preferences/shared_preferences.dart';

/// A room-dimension unit the user can choose in Profile → Measurement unit.
///
/// [storageValue] is the stable string persisted to SharedPreferences; it is
/// intentionally decoupled from the enum's index so reordering the values can
/// never silently remap a previously saved choice.
enum MeasurementUnit {
  centimetres('centimetres', 'Centimetres', 'cm'),
  metres('metres', 'Metres', 'm'),
  feet('feet', 'Feet', 'ft'),
  inches('inches', 'Inches', 'in');

  const MeasurementUnit(this.storageValue, this.label, this.code);

  /// Persisted token (e.g. `centimetres`).
  final String storageValue;

  /// Display name (e.g. `Centimetres`).
  final String label;

  /// Short trailing code (e.g. `cm`).
  final String code;

  /// Resolves a stored token back to a unit, defaulting to centimetres for a
  /// null or unrecognized value.
  static MeasurementUnit fromStorage(String? value) {
    for (final unit in MeasurementUnit.values) {
      if (unit.storageValue == value) return unit;
    }
    return MeasurementUnit.centimetres;
  }

  /// How many of this unit span one metre. The design flow stores room
  /// dimensions in metres; this factor converts to and from the user's unit.
  double get unitsPerMetre {
    switch (this) {
      case MeasurementUnit.centimetres:
        return 100.0;
      case MeasurementUnit.metres:
        return 1.0;
      case MeasurementUnit.feet:
        return 3.280839895013123;
      case MeasurementUnit.inches:
        return 39.37007874015748;
    }
  }

  /// Converts a value in metres into this unit (e.g. 4 m → 400 cm).
  double fromMetres(double metres) => metres * unitsPerMetre;

  /// Converts a value expressed in this unit back into metres.
  double toMetres(double value) => value / unitsPerMetre;
}

/// Reads and writes the user's chosen [MeasurementUnit] under one namespaced
/// key, matching the app's `forge_*` SharedPreferences convention.
class MeasurementUnitPreference {
  MeasurementUnitPreference._();

  static const String _key = 'forge_measurement_unit';

  /// The unit a fresh install starts on.
  static const MeasurementUnit defaultUnit = MeasurementUnit.centimetres;

  /// Returns the saved unit, or [defaultUnit] if none is saved or the read
  /// fails for any reason.
  static Future<MeasurementUnit> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return MeasurementUnit.fromStorage(prefs.getString(_key));
    } catch (_) {
      return defaultUnit;
    }
  }

  /// Persists [unit] so the choice survives navigation and app restarts.
  static Future<void> save(MeasurementUnit unit) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, unit.storageValue);
  }
}
