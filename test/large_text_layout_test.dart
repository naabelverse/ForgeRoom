// Findings of the AI phone testers (forgeroom-testers run 47482753995):
// overflow at font scale 1.3 on a small phone, and a sign-up error shown
// below the fold.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/widgets/product_card.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/pdf_preview_screen.dart';
import 'package:forgeroom/screens/report_screen.dart';
import 'package:forgeroom/screens/landing_screen.dart';
import 'package:forgeroom/screens/loading_screen.dart';
import 'package:forgeroom/screens/register_screen.dart';
import 'package:forgeroom/screens/input_screen.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/utils/theme.dart';
import 'package:forgeroom/widgets/auth_widgets.dart';
import 'package:forgeroom/widgets/forge_button.dart';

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

  // Run 18, aminah 33: "KLEPPSTAD Wardrobe with 2 d..." cut at two lines.
  testWidgets('a long product name shows whole at font scale 1.3', (tester) async {
    smallPhoneLargeText(tester);
    const name = 'KLEPPSTAD Wardrobe with 2 doors, white, 79x176 cm';
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: EdgeInsets.all(16),
          child: ProductCard(
              product: FurnitureProduct(name: name, retailer: 'IKEA Malaysia', price: 'RM499')),
        ),
      ),
    ));
    await useAlbertSans(tester, [name]);
    expect(tester.renderObject<RenderParagraph>(find.text(name)).didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every generating step fits a small phone at font scale 1.3', (tester) async {
    smallPhoneLargeText(tester);
    SharedPreferences.setMockInitialValues({});
    final flow = DesignFlowProvider(auth: AuthService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: MaterialApp(theme: AppTheme.light(), home: LoadingScreen(onWaitAtHome: () {})),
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

  // Run 12, aminah 40: "Downlo..." in the PDF preview bar.
  testWidgets('PDF preview shows Download and Share whole at font scale 1.3', (tester) async {
    smallPhoneLargeText(tester);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: const PdfPreviewScreen(
        previewOverride: SizedBox(),
        report: DesignReport(
          title: 'T', roomType: 'Bedroom', style: 'Modern', description: '',
          dimensions: RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
          vlmAnalysis: '', layoutRecommendations: [], colorPalette: [],
          decorationIdeas: [], furniture: []),
      ),
    ));
    await useAlbertSans(tester, ['Download', 'Share']);
    for (final t in ['Download', 'Share']) {
      // 10 % spare: the test fit Download by 0.3 dp while the phone cut it.
      final rp = tester.renderObject<RenderParagraph>(find.text(t));
      expect(rp.getMaxIntrinsicWidth(double.infinity) * 1.1, lessThanOrEqualTo(rp.constraints.maxWidth),
          reason: '$t has no room to spare');
    }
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

  // Run 10, aminah 12, 21, 27: the Generate bar (button, quota, "Still needed")
  // plus the nav left about 350 of 568 dp for the form.
  Future<void> pumpForm(WidgetTester tester, {VoidCallback? onClose}) async {
    dotenv.testLoad();
    smallPhoneLargeText(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: DesignFlowProvider(auth: AuthService()),
      child: MaterialApp(theme: AppTheme.light(), home: Scaffold(body: SafeArea(child: InputScreen(onClose: onClose ?? () {})))),
    ));
    await tester.pumpAndSettle();
    tester.takeException(); // the test font's square glyphs overflow rows a phone fits
  }

  testWidgets('create form keeps most of a small phone at font scale 1.3', (tester) async {
    await pumpForm(tester);
    await useAlbertSans(tester, ['Add a photo (+3)']);
    expect(find.textContaining('Still needed'), findsNothing);
    final form = tester.getRect(find.byType(SingleChildScrollView));
    expect(form.height, greaterThanOrEqualTo(460), reason: 'the bottom bar takes too much of the screen');
  });

  testWidgets('"Add a photo (+N)" scrolls to the first missing section; X closes', (tester) async {
    var closed = false;
    await pumpForm(tester, onClose: () => closed = true);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Add a photo of the room')).bottom, lessThan(0));
    await tester.tap(find.text('Add a photo (+3)'));
    await tester.pumpAndSettle();
    final photo = tester.getRect(find.text('Add a photo of the room'));
    final form = tester.getRect(find.byType(SingleChildScrollView));
    expect(photo.top, greaterThanOrEqualTo(form.top));
    expect(photo.bottom, lessThanOrEqualTo(form.bottom));
    await tester.tap(find.bySemanticsLabel('Close design'));
    expect(closed, isTrue);
  });

  // Run 10, aminah 33, 34: "AI can make mistakes" in the pinned footer pushed
  // the rating buttons half under it.
  testWidgets('result footer holds only the buttons at font scale 1.3', (tester) async {
    smallPhoneLargeText(tester);
    const r = DesignReport(
      localId: 'l1',
      generatedImageUrl: 'https://example.com/r.png',
      title: 'Bright Scandi Bedroom with Study Nook',
      roomType: 'Bedroom',
      style: 'Scandinavian',
      description: '',
      dimensions: RoomDimensions(lengthM: 3.5, widthM: 3, heightM: 2.5),
      vlmAnalysis: '',
      layoutRecommendations: [],
      colorPalette: [],
      decorationIdeas: [],
      furniture: [],
    );
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: DesignFlowProvider(auth: AuthService())..viewReport(r)),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const ReportScreen()),
    ));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    tester.takeException();
    await useAlbertSans(tester, ['Save to history']);
    final footer = tester.getRect(find.ancestor(of: find.text('Save to history'), matching: find.byType(SafeArea)).first);
    // Buttons only: 16 + 54 + 16 dp. With the AI line it was about 135 dp.
    expect(footer.height, lessThanOrEqualTo(90), reason: 'footer pushes the rating card under it');
    expect(find.descendant(of: find.byType(SafeArea).last, matching: find.textContaining('AI can make mistakes')), findsNothing);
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

  // Runs 10-22 farid (AR): on a 360x780 web screen only the top of Create
  // account showed. Mockup A: a tighter form shows the whole button.
  testWidgets('sign-up shows the whole Create account button at 360x780', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AuthNotifier(AuthService()),
      child: MaterialApp(theme: AppTheme.light(), home: const RegisterScreen()),
    ));
    await tester.pumpAndSettle();
    // Real faces for every text, so line breaks match the phone.
    final families = <String>{};
    for (final e in find.byType(RichText).evaluate()) {
      final f = (e.renderObject! as RenderParagraph).text.style?.fontFamily;
      if (f != null) families.add(f);
    }
    for (final f in families) {
      final file = f.contains('Young') ? 'YoungSerif-Regular' : f.toLowerCase().contains('bold') || f.contains('w7') || f.contains('w6') ? 'AlbertSans-Bold' : 'AlbertSans-Regular';
      await tester.runAsync(() => (FontLoader(f)..addFont(rootBundle.load('assets/fonts/$file.ttf'))).load());
    }
    await tester.binding.handleSystemMessage({'type': 'fontsChange'});
    await tester.pumpAndSettle();
    final button = tester.getRect(find.widgetWithText(ForgeButton, 'Create account'));
    expect(button.bottom, lessThanOrEqualTo(780), reason: 'Create account cut at y=${button.bottom}');
  });
}
