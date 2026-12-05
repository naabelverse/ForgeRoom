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
import 'package:forgeroom/screens/input_screen.dart';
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

  // The test font draws square glyphs with tight lines, unlike Albert Sans.
  // Load the bundled face under each text's family so sizes are the phone's
  // (Bold for the button weights: a little wider, so on the safe side).
  Future<void> useAlbertSans(WidgetTester tester, List<String> texts) async {
    for (final t in texts) {
      final style = tester.renderObject<RenderParagraph>(find.text(t)).text.style!;
      final bold = (style.fontWeight ?? FontWeight.w400).value >= 500;
      await tester.runAsync(() => (FontLoader(style.fontFamily!)
            ..addFont(rootBundle.load('assets/fonts/AlbertSans-${bold ? 'Bold' : 'Regular'}.ttf')))
          .load());
    }
    await tester.binding.handleSystemMessage({'type': 'fontsChange'});
    await tester.pumpAndSettle();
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
    await useAlbertSans(tester, ['Decline']);
    RenderParagraph decline() => tester.renderObject<RenderParagraph>(find.text('Decline'));
    expect(decline().didExceedMaxLines, isFalse, reason: 'Decline is cut off');
  });

  // Run 6, anna 14: the subtitle sat flush against the fixed 16:7 photo card.
  testWidgets('empty photo card keeps its text inset at font scale 1.3', (tester) async {
    dotenv.testLoad();
    smallPhoneLargeText(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: DesignFlowProvider(auth: AuthService()),
      child: MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Required, so the result fits your space.'), 100,
        scrollable: find.byType(Scrollable).first);
    tester.takeException(); // the test font's square glyphs overflow rows a phone fits
    await useAlbertSans(tester, ['Add a photo of the room', 'Required, so the result fits your space.']);
    expect(tester.takeException(), isNull, reason: 'photo card overflowed');
    final card = tester.getRect(find.ancestor(of: find.text('Add a photo of the room'), matching: find.byType(InkWell)).first);
    final sub = tester.getRect(find.text('Required, so the result fits your space.'));
    // Inset from every edge, not flush against it (it read as spilling out).
    expect(sub.left - card.left, greaterThanOrEqualTo(12), reason: 'subtitle touches the card edge');
    expect(card.bottom - sub.bottom, greaterThanOrEqualTo(12), reason: 'subtitle touches the card bottom');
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
