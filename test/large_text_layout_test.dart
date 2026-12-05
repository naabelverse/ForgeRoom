// Findings of the AI phone testers (forgeroom-testers run 47482753995):
// overflow at font scale 1.3 on a small phone, and a sign-up error shown
// below the fold.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/landing_screen.dart';
import 'package:forgeroom/screens/loading_screen.dart';
import 'package:forgeroom/screens/register_screen.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/utils/theme.dart';
import 'package:forgeroom/widgets/auth_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Nexus 5 window above the nav bar: 360x592 dp, of which the status bar
  // takes 24 dp (568 dp left inside SafeArea), text at 130 %.
  void smallPhoneLargeText(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 1776);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 72);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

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

  testWidgets('landing fits a small phone at font scale 1.3, buttons on screen', (tester) async {
    smallPhoneLargeText(tester);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const LandingScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'landing overflowed');
    expect(tester.getBottomRight(find.text('Log in')).dy, lessThanOrEqualTo(592));
  });

  testWidgets('landing keeps the photo and both buttons on a normal phone', (tester) async {
    // Galaxy S24 in Chrome: 360x780 dp, text at 100 %.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: const LandingScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.getBottomRight(find.text('Log in')).dy, lessThanOrEqualTo(780));
  });

  testWidgets('terms dialog shows Decline whole at font scale 1.3', (tester) async {
    dotenv.testLoad();
    smallPhoneLargeText(tester);
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AuthNotifier(AuthService()),
      child: MaterialApp(theme: AppTheme.light(), home: const RegisterScreen()),
    ));
    final box = find.byType(Checkbox).first;
    await tester.ensureVisible(box);
    await tester.tap(box);
    await tester.pumpAndSettle();
    // The test font draws square glyphs, about twice as wide as Albert Sans;
    // load the real face (Bold, a little wider than the button's weight)
    // under the button's family so the width is the phone's.
    RenderParagraph decline() => tester.renderObject<RenderParagraph>(find.text('Decline'));
    final family = decline().text.style!.fontFamily!;
    await tester.runAsync(() => (FontLoader(family)
          ..addFont(rootBundle.load('assets/fonts/AlbertSans-Bold.ttf')))
        .load());
    await tester.binding.handleSystemMessage({'type': 'fontsChange'});
    await tester.pumpAndSettle();
    expect(decline().didExceedMaxLines, isFalse, reason: 'Decline is cut off');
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
