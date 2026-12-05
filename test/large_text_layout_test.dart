// Findings of the AI phone testers (forgeroom-testers run 47482753995):
// overflow at font scale 1.3 on a small phone, and a sign-up error shown
// below the fold.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/landing_screen.dart';
import 'package:forgeroom/screens/loading_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/utils/theme.dart';
import 'package:forgeroom/widgets/auth_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Nexus 5 with status and nav bars: 360x592 dp, text at 130 %.
  void smallPhoneLargeText(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 1776);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('landing fits a small phone at font scale 1.3', (tester) async {
    smallPhoneLargeText(tester);
    // Shorter than the Nexus 5 (500 dp): the test font is not the app's, so
    // squeeze until the content no longer fits, as on the device (7 px overflow).
    tester.view.physicalSize = const Size(1080, 1500);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const LandingScreen()));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('every generating step fits a small phone at font scale 1.3', (tester) async {
    smallPhoneLargeText(tester);
    SharedPreferences.setMockInitialValues({});
    final flow = DesignFlowProvider(auth: AuthService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: MaterialApp(theme: AppTheme.light(), home: const LoadingScreen()),
    ));
    for (final stage in [
      DesignFlowStage.analyzingImage,
      DesignFlowStage.generatingDesign,
      DesignFlowStage.fetchingProducts,
      DesignFlowStage.renderingImage,
    ]) {
      flow.stage = stage;
      flow.notifyListeners(); // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: '$stage overflowed');
    }
  });

  testWidgets('an error note below the fold scrolls itself into view', (tester) async {
    final show = ValueNotifier(false);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: show,
          builder: (_, on, __) => SingleChildScrollView(child: Column(children: [
            const SizedBox(height: 2000),
            if (on) const ErrorNote('Email already registered'),
            const SizedBox(height: 400),
          ])),
        ),
      ),
    ));
    show.value = true;
    await tester.pumpAndSettle();
    final y = tester.getCenter(find.text('Email already registered')).dy;
    expect(y, inInclusiveRange(0, tester.view.physicalSize.height / tester.view.devicePixelRatio));
  });
}
