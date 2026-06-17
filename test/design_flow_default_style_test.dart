import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  // SharedPreferences' mock uses a platform channel, which needs the binding.
  TestWidgetsFlutterBinding.ensureInitialized();

  DesignFlowProvider makeProvider() => DesignFlowProvider(auth: AuthService());

  group('DesignFlowProvider default-style seeding', () {
    test('starts on Minimalist before any preference load', () {
      SharedPreferences.setMockInitialValues({});
      final p = makeProvider();
      expect(p.style, 'Minimalist');
    });

    test('loadDefaultStyle seeds a saved concrete style for a fresh design',
        () async {
      SharedPreferences.setMockInitialValues(
          {'forge_default_style': 'Japandi'});
      final p = makeProvider();
      await p.loadDefaultStyle();
      expect(p.style, 'Japandi');
      // A freshly-seeded default is not "unsaved work".
      expect(p.hasUnsavedInput, isFalse);
    });

    test('loadDefaultStyle does NOT override an explicit choice', () async {
      SharedPreferences.setMockInitialValues(
          {'forge_default_style': 'Japandi'});
      final p = makeProvider();
      // Mirrors an Explore deep-link or the user tapping a style.
      p.setStyle('Industrial');
      await p.loadDefaultStyle();
      expect(p.style, 'Industrial');
    });

    test('loadDefaultStyle with Auto leaves the style on Minimalist', () async {
      SharedPreferences.setMockInitialValues({}); // Auto
      final p = makeProvider();
      await p.loadDefaultStyle();
      expect(p.style, 'Minimalist');
      expect(p.hasUnsavedInput, isFalse);
    });

    test('reset returns the style to the resolved default', () async {
      SharedPreferences.setMockInitialValues({'forge_default_style': 'Modern'});
      final p = makeProvider();
      await p.loadDefaultStyle();
      p.setStyle('Tropical');
      expect(p.hasUnsavedInput, isTrue);
      p.reset();
      expect(p.style, 'Modern');
      expect(p.hasUnsavedInput, isFalse);
    });

    test('hasUnsavedInput flags a real change away from the default', () async {
      SharedPreferences.setMockInitialValues(
          {'forge_default_style': 'Japandi'});
      final p = makeProvider();
      await p.loadDefaultStyle();
      expect(p.hasUnsavedInput, isFalse);
      p.setStyle('Modern');
      expect(p.hasUnsavedInput, isTrue);
    });
  });
}
