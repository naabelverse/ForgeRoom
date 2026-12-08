import 'package:shared_preferences/shared_preferences.dart';

import '../services/hidden_styles.dart';
import 'constants.dart';

/// Reads and writes the user's chosen "Default style" (Profile → Preferences).
///
/// Stored as a raw string — either the [auto] sentinel or one of
/// [AppConstants.designStyles] — because style is already a plain `String`
/// everywhere in the design flow (provider, report, prompts). Keeping the
/// preference string-based avoids a second, parallel vocabulary to keep in
/// sync, and mirrors `MeasurementUnitPreference`'s single-key `forge_*`
/// approach.
class DefaultStylePreference {
  DefaultStylePreference._();

  static const String _key = 'forge_default_style';

  /// Sentinel meaning "no forced preference" — resolves to [fallbackStyle].
  static const String auto = 'Auto';

  /// What [auto] resolves to: no style, so the user must pick one per design
  /// (style is required on the Input screen). Must stay equal to
  /// `DesignFlowProvider`'s initial style.
  static const String fallbackStyle = '';

  /// The value a fresh install starts on.
  static const String defaultValue = auto;

  /// All selectable options: [auto] first, then the app's design styles.
  /// Derived from [AppConstants.designStyles] so the two can never drift.
  static const List<String> options = [auto, ...AppConstants.designStyles];

  /// Returns the saved value, or [auto] if none is saved, the value is no
  /// longer a known option, or the read fails for any reason.
  static Future<String> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      // A hidden style loads as Auto but stays saved, so un-hiding restores it.
      if (saved != null && options.contains(saved) && HiddenStyles.instance.isShown(saved)) return saved;
      return auto;
    } catch (_) {
      return auto;
    }
  }

  /// Persists [value] so the choice survives navigation and app restarts.
  static Future<void> save(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value);
  }

  /// The concrete style to seed a new design with: the saved style, or
  /// [fallbackStyle] when [auto] (or an unknown value) is stored.
  static Future<String> resolvedStyleName() async {
    final value = await load();
    if (value == auto || !AppConstants.designStyles.contains(value)) {
      return fallbackStyle;
    }
    return value;
  }
}
