import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:forgeroom/utils/constants.dart';
import 'package:forgeroom/services/hidden_styles.dart';
import 'package:forgeroom/utils/default_style.dart';

void main() {
  // SharedPreferences' mock uses a platform channel, which needs the binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DefaultStylePreference options', () {
    test('lists Auto first, then every design style', () {
      expect(DefaultStylePreference.options.first, DefaultStylePreference.auto);
      expect(
        DefaultStylePreference.options.sublist(1),
        AppConstants.designStyles,
      );
    });

    test('every non-Auto option is a real design style (drift guard)', () {
      for (final option in DefaultStylePreference.options) {
        if (option == DefaultStylePreference.auto) continue;
        expect(AppConstants.designStyles, contains(option));
      }
    });
  });

  group('hidden styles', () {
    tearDown(() => HiddenStyles.instance.setHidden(const []));

    test('hidden saved default loads as Auto and is kept', () async {
      SharedPreferences.setMockInitialValues({});
      await DefaultStylePreference.save('Japandi');
      HiddenStyles.instance.setHidden(['Japandi']);
      expect(await DefaultStylePreference.load(), 'Auto');
      expect(await DefaultStylePreference.resolvedStyleName(), '');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('forge_default_style'), 'Japandi');
      HiddenStyles.instance.setHidden(const []);
      expect(await DefaultStylePreference.load(), 'Japandi');
    });
  });

  group('DefaultStylePreference load/save', () {
    test('defaults to Auto when nothing is saved', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await DefaultStylePreference.load(), DefaultStylePreference.auto);
    });

    test('round-trips Auto and every style through save then load', () async {
      for (final option in DefaultStylePreference.options) {
        SharedPreferences.setMockInitialValues({});
        await DefaultStylePreference.save(option);
        expect(await DefaultStylePreference.load(), option);
      }
    });

    test('falls back to Auto for an unrecognized stored value', () async {
      SharedPreferences.setMockInitialValues(
        {'forge_default_style': 'Brutalist'},
      );
      expect(await DefaultStylePreference.load(), DefaultStylePreference.auto);
    });
  });

  group('DefaultStylePreference.resolvedStyleName', () {
    test('Auto resolves to no style', () async {
      SharedPreferences.setMockInitialValues({});
      expect(
        await DefaultStylePreference.resolvedStyleName(),
        DefaultStylePreference.fallbackStyle,
      );
    });

    test('a concrete style resolves to itself', () async {
      SharedPreferences.setMockInitialValues(
        {'forge_default_style': 'Japandi'},
      );
      expect(await DefaultStylePreference.resolvedStyleName(), 'Japandi');
    });

    test('an unknown stored value resolves to the fallback style', () async {
      SharedPreferences.setMockInitialValues(
        {'forge_default_style': 'Brutalist'},
      );
      expect(
        await DefaultStylePreference.resolvedStyleName(),
        DefaultStylePreference.fallbackStyle,
      );
    });
  });
}
