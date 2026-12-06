import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:forgeroom/widgets/design_rating_card.dart';
import 'package:forgeroom/models/design_rating.dart';
import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/pdf_preview_screen.dart';
import 'package:forgeroom/screens/report_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/storage_service.dart';
import 'package:forgeroom/utils/price_format.dart';
import 'package:forgeroom/utils/theme.dart';
import 'package:forgeroom/widgets/color_swatch.dart';

/// A fresh design whose picture failed (AE); [retryWorks] decides the one retry.
class _FailedRender extends DesignFlowProvider {
  _FailedRender(this.retryWorks) : super(auth: AuthService());
  final bool retryWorks;
  bool _can = true;
  bool _refunded = true;
  @override
  bool get canRetryRender => _can;
  @override
  bool get renderRefunded => _refunded;
  @override
  Future<bool> retryRender() async {
    _can = false;
    if (retryWorks) {
      _refunded = false;
      report = report!.copyWith(generatedImageUrl: 'https://x/r.png');
    }
    notifyListeners();
    return retryWorks;
  }
}

void main() {
  groupAnalysisChecks();
  dotenv.testLoad();

  test('estimated total sums mixed price strings and keeps the currency', () {
    expect(formatEstimatedTotal(['RM 2,499', 'RM449', null, 'RM 199.00', 'RM 699']), 'RM 3,846');
    expect(formatEstimatedTotal(['RM 10.50', 'RM 0.25']), 'RM 10.75');
    expect(formatEstimatedTotal([null, 'Price on request']), isNull);
  });

  testWidgets('each tab shows only its own section', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final flow = DesignFlowProvider(auth: AuthService())
      ..viewReport(const DesignReport(
        title: 'Warm Japandi living room',
        roomType: 'Living room',
        style: 'Japandi',
        description: '',
        dimensions: RoomDimensions(lengthM: 4.2, widthM: 3.6, heightM: 2.7),
        vlmAnalysis: 'A bright room with a big window.',
        layoutRecommendations: ['Float the sofa off the wall.'],
        colorPalette: [ColorSwatchEntry(name: 'Clay', hex: '#A84E2A')],
        decorationIdeas: ['Linen curtains.'],
        furniture: [
          FurnitureProduct(name: 'LISABO coffee table', retailer: 'IKEA', price: 'RM 449'),
          FurnitureProduct(name: 'Rug', retailer: 'Search on IKEA Malaysia'),
        ],
      ));

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: const MaterialApp(home: ReportScreen()),
    ));

    // Shop is first; one unpriced piece marks the total as a floor.
    expect(find.text('LISABO coffee table'), findsOneWidget);
    expect(find.text('RM 449+'), findsOneWidget);
    expect(find.text('Float the sofa off the wall.'), findsNothing);

    await tester.tap(find.text('Layout'));
    await tester.pump();
    expect(find.text('Float the sofa off the wall.'), findsOneWidget);
    expect(find.text('LISABO coffee table'), findsNothing);

    await tester.tap(find.text('Colours'));
    await tester.pump();
    expect(find.text('Clay'), findsOneWidget);

    await tester.tap(find.text('Notes'));
    await tester.pump();
    expect(find.text('Linen curtains.'), findsOneWidget);
    expect(find.text('A bright room with a big window.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Run 23, aminah 38 vs 44: the header said "Palette: 5 colours" (it shows at
  // most 5 dots) while the Colours tab and the PDF listed all 6.
  testWidgets('header palette label counts every colour, not just the dots', (tester) async {
    final sem = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flow = DesignFlowProvider(auth: AuthService())
      ..viewReport(DesignReport(
        title: 'T',
        roomType: 'Bedroom',
        style: 'Modern',
        description: '',
        dimensions: const RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
        vlmAnalysis: '',
        layoutRecommendations: const [],
        colorPalette: [for (var i = 0; i < 6; i++) ColorSwatchEntry(name: 'C$i', hex: '#A84E2A')],
        decorationIdeas: const [],
        furniture: const [],
      ));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: const MaterialApp(home: ReportScreen()),
    ));
    // The label merges with the title and style line, so match within it.
    expect(find.bySemanticsLabel(RegExp('Palette: 6 colours')), findsOneWidget);
    // Run 26, aminah 38: the header drew only 5 of the 6 dots.
    final dots = find.byWidgetPredicate((w) => w is Container &&
        w.decoration is BoxDecoration &&
        (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
        (w.decoration! as BoxDecoration).color == const Color(0xFFA84E2A));
    expect(dots, findsNWidgets(6));
    sem.dispose();
  });

  for (final id in [null, 'abc']) {
    testWidgets('Shop tab link to all my shopping ${id == null ? "is hidden" : "shows"} when id is $id', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final flow = DesignFlowProvider(auth: AuthService())
        ..viewReport(DesignReport(
          id: id,
          title: 'T',
          roomType: 'Bedroom',
          style: 'Modern',
          description: '',
          dimensions: const RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
          vlmAnalysis: '',
          layoutRecommendations: const [],
          colorPalette: const [],
          decorationIdeas: const [],
          furniture: const [FurnitureProduct(name: 'Rug', retailer: 'IKEA', price: 'RM 99')],
        ));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: flow),
          ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ));
      expect(find.text('See all my shopping →'), id == null ? findsNothing : findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('Before shows the whole photo, not a split', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // 1x1 PNG
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
    final flow = DesignFlowProvider(auth: AuthService())
      ..setPhoto(png)
      ..viewReport(const DesignReport(
        localId: 'x',
        generatedImageUrl: 'https://example.com/r.png',
        title: 'T',
        roomType: 'Bedroom',
        style: 'Modern',
        description: '',
        dimensions: RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
        vlmAnalysis: '',
        layoutRecommendations: [],
        colorPalette: [],
        decorationIdeas: [],
        furniture: [],
      ));

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: const MaterialApp(home: ReportScreen()),
    ));

    final photo = find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage);
    expect(photo, findsNothing); // opens on the whole render
    // X (run 17): the render is still loading here; say so, not bare palette stripes.
    expect(find.text('Loading picture…'), findsOneWidget);
    await tester.tap(find.text('Before'));
    await tester.pump(const Duration(milliseconds: 300));
    final frame = tester.getSize(find.ancestor(of: photo, matching: find.byType(AspectRatio)).first);
    expect(tester.getSize(photo).width, closeTo(frame.width, 1));
    await tester.pump(const Duration(seconds: 5)); // let entrance animations finish
  });

  for (final budget in [2000, null]) {
    testWidgets('budget note ${budget == null ? "is hidden without" : "shows with"} a budget', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final flow = DesignFlowProvider(auth: AuthService())
        ..viewReport(DesignReport(
          budgetRm: budget,
          title: 'T',
          roomType: 'Bedroom',
          style: 'Modern',
          description: '',
          dimensions: const RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
          vlmAnalysis: '',
          layoutRecommendations: const [],
          colorPalette: const [],
          decorationIdeas: const [],
          furniture: const [
            FurnitureProduct(name: 'Sofa', retailer: 'IKEA', price: 'RM 1,800'),
            FurnitureProduct(name: 'Lamp', retailer: 'IKEA', price: 'RM 320'),
          ],
        ));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: flow),
          ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ));
      expect(find.byKey(const Key('budget-note')),
          budget == null ? findsNothing : findsOneWidget);
      expect(find.text('RM 120 over your RM 2,000 budget'),
          budget == null ? findsNothing : findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('with no priced piece the report still shows the budget, like the PDF', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flow = DesignFlowProvider(auth: AuthService())
      ..viewReport(const DesignReport(
        budgetRm: 2000,
        title: 'T',
        roomType: 'Bedroom',
        style: 'Modern',
        description: '',
        dimensions: RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
        vlmAnalysis: '',
        layoutRecommendations: [],
        colorPalette: [],
        decorationIdeas: [],
        furniture: [FurnitureProduct(name: 'Sofa', retailer: 'Search on IKEA Malaysia')],
      ));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: const MaterialApp(home: ReportScreen()),
    ));
    expect(find.text('Budget RM 2,000'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('budget note within budget reads in olive', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flow = DesignFlowProvider(auth: AuthService())
      ..viewReport(const DesignReport(
        budgetRm: 2000,
        title: 'T',
        roomType: 'Bedroom',
        style: 'Modern',
        description: '',
        dimensions: RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
        vlmAnalysis: '',
        layoutRecommendations: [],
        colorPalette: [],
        decorationIdeas: [],
        furniture: [
          FurnitureProduct(name: 'Sofa', retailer: 'IKEA', price: 'RM1,500'),
          FurnitureProduct(name: 'Lamp', retailer: 'IKEA', price: 'RM280'),
        ],
      ));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: const MaterialApp(home: ReportScreen()),
    ));
    final note = find.text('Within your RM 2,000 budget');
    expect(note, findsOneWidget);
    expect(tester.widget<Text>(note).style?.color, ForgeColors.olive);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Share opens the share sheet; PDF plan opens the PDF preview', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final flow = DesignFlowProvider(auth: AuthService())
      ..viewReport(const DesignReport(
        title: 'T',
        roomType: 'Bedroom',
        style: 'Modern',
        description: '',
        dimensions: RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
        vlmAnalysis: '',
        layoutRecommendations: [],
        colorPalette: [],
        decorationIdeas: [],
        furniture: [],
      ));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
      ],
      child: const MaterialApp(home: ReportScreen()),
    ));
    await tester.tap(find.byTooltip('Share design'));
    await tester.pumpAndSettle();
    // No render url: the sheet says so and Share image stays off.
    expect(find.text('Share your design'), findsOneWidget);
    expect(find.text("The image isn't available right now."), findsOneWidget);
    await tester.tap(find.text('PDF plan'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(find.text('Share your design'), findsNothing);
  });

  group('rating and stored room photo', () {
    final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
    final rated = <DesignRating>[];

    DesignReport design({String? id, String? photo}) => DesignReport(
          id: id,
          roomPhotoUrl: photo,
          generatedImageUrl: 'https://example.com/r.png',
          title: 'T',
          roomType: 'Bedroom',
          style: 'Modern',
          description: '',
          dimensions: const RoomDimensions(lengthM: 3, widthM: 3, heightM: 2.7),
          vlmAnalysis: '',
          layoutRecommendations: const [],
          colorPalette: const [],
          decorationIdeas: const [],
          furniture: const [],
        );

    Future<void> open(WidgetTester tester, DesignReport r) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final flow = DesignFlowProvider(auth: AuthService(), storage: _RateStorage(r))
        ..viewReport(r);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: flow),
          ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    }

    setUp(() {
      _rated = rated..clear();
      _savedCount = 0;
      _png = png;
    });

    // Runs 8 and 9 (farid): the rating was only reachable after Save.
    testWidgets('rating a fresh design saves it first, then rates it', (tester) async {
      await open(tester, design().copyWith(localId: 'l1'));
      expect(find.text("How's this design?"), findsOneWidget);
      expect(find.text('Rating saves it to History.'), findsOneWidget);
      final before = tester.getSize(find.byType(DesignRatingCard)).height;
      await tester.tap(find.text('Love it'));
      await tester.pumpAndSettle();
      expect(_savedCount, 1);
      expect(rated.single.liked, isTrue);
      expect(find.text('Thanks for your rating.'), findsOneWidget);
      expect(find.text('Saved to history'), findsOneWidget);
      expect(find.text('Rating saves it to History.'), findsNothing);
      expect(find.text('Saved in History.'), findsOneWidget);
      // Run 29 (farid): the card used to shrink ~20 px here.
      expect(tester.getSize(find.byType(DesignRatingCard)).height, greaterThanOrEqualTo(before));
    });

    // Run 13 (farid 36, 37): "Rating saves it to History." was only true for
    // Love it; Not quite waited for Send, so leaving still asked to save.
    testWidgets('Not quite on a fresh design saves and rates at once; Send adds reasons', (tester) async {
      await open(tester, design().copyWith(localId: 'l1'));
      await tester.tap(find.text('Not quite'));
      await tester.pumpAndSettle();
      expect(_savedCount, 1);
      expect(rated.single.liked, isFalse);
      expect(find.text('Saved to history'), findsOneWidget);
      await tester.tap(find.text('Over my budget'));
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(_savedCount, 1);
      expect(rated.last.reasons, isNotEmpty);
    });

    testWidgets('a report with neither id nor localId shows no rating', (tester) async {
      await open(tester, design());
      expect(find.text("How's this design?"), findsNothing);
    });

    testWidgets('rating card shows for a saved design', (tester) async {
      await open(tester, design(id: 'd1'));
      expect(find.text("How's this design?"), findsOneWidget);
      expect(find.text('Saved in History.'), findsNothing);
    });

    // Run 7 (farid): back from an unsaved result lost the design, still counted.
    Future<DesignFlowProvider> openPushed(WidgetTester tester, DesignReport r, {VoidCallback? onLeft}) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final flow = DesignFlowProvider(auth: AuthService(), storage: _RateStorage(r))..viewReport(r);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: flow),
          ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ],
        child: MaterialApp(
          home: Builder(builder: (c) => TextButton(
              onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => ReportScreen(onLeft: onLeft))),
              child: const Text('open'))),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      return flow;
    }

    testWidgets('leaving an unsaved design asks first, by back or by X', (tester) async {
      final flow = await openPushed(tester, design());
      await tester.binding.handlePopRoute(); // system / browser back
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsOneWidget);
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(find.text('Save to history'), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text('Save to history'), findsNothing);
      expect(find.text('open'), findsOneWidget);
      expect(flow.report, isNull); // left like X always did: flow reset
    });

    // Run 11 (farid): Save, then X while the save was still in flight, showed
    // "isn't in History yet" over a button that then read "Saved to history".
    testWidgets('X during a save waits for it, then leaves without asking', (tester) async {
      _saveGate = Completer<void>();
      addTearDown(() => _saveGate = null);
      await openPushed(tester, design());
      await tester.tap(find.text('Save to history'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close'));
      await tester.pump();
      _saveGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    // Run 12 (aminah, farid): leaving a result dropped people on a half-filled
    // form. The user chose: go to Home with the form cleared, so every way out
    // of the result reports it.
    testWidgets('onLeft fires on Leave, on back from a saved design, not on Stay', (tester) async {
      var left = 0;
      await openPushed(tester, design(), onLeft: () => left++);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(left, 0);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(left, 1);

      await openPushed(tester, design(id: 'd1'), onLeft: () => left++);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
      expect(left, 2);
    });

    testWidgets('a saved design leaves by back without asking', (tester) async {
      await openPushed(tester, design(id: 'd1'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    for (final id in [null, 'd1']) {
      testWidgets('footer reads ${id == null ? "Save" : "Saved"} to history when id is $id', (tester) async {
        await open(tester, design(id: id));
        expect(find.text(id == null ? 'Save to history' : 'Saved to history'), findsOneWidget);
      });
    }

    testWidgets('Love it submits a liked rating', (tester) async {
      await open(tester, design(id: 'd1'));
      await tester.tap(find.text('Love it'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(rated.single.liked, true);
      expect(find.text('Thanks for your rating.'), findsOneWidget);
    });

    testWidgets('Not quite shows reasons and sends them with the note', (tester) async {
      await open(tester, design(id: 'd1'));
      await tester.tap(find.text('Not quite'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text('What was off?'), findsOneWidget);
      await tester.tap(find.text('Over my budget'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'too pricey');
      await tester.ensureVisible(find.text('Send'));
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      // The tap rates at once (run 13); Send updates it with the reasons.
      expect(rated.length, 2);
      expect(rated.first.reasons, isEmpty);
      expect(rated.last.liked, false);
      expect(rated.last.reasons, ['over_budget']);
      expect(rated.last.comment, 'too pricey');
    });

    testWidgets('a failed save shows the error and keeps the selection', (tester) async {
      _rateThrows = true;
      addTearDown(() => _rateThrows = false);
      await open(tester, design(id: 'd1'));
      await tester.tap(find.text('Love it'));
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(find.text("Couldn't save your rating. Try again."), findsOneWidget);
      expect(find.text('Thanks for your rating.'), findsNothing);
    });

    // Run 15 (farid 20 vs 30): the 50 % slider hid the bed in the render's
    // left half. The user picked B: the whole render first, a Before/After switch.
    testWidgets('Before/After opens on the whole render; Before shows the stored photo', (tester) async {
      await open(tester, design(id: 'd1', photo: 'https://x/room.jpg'));
      final photo = find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage);
      expect(photo, findsNothing);
      expect(find.byType(Slider), findsNothing);
      // Run 16 (aminah 43): the segments were 36 dp, under the 48 dp target.
      for (final t in ['Before', 'After']) {
        final seg = find.ancestor(of: find.text(t), matching: find.byType(AnimatedContainer)).first;
        expect(tester.getSize(seg).height, greaterThanOrEqualTo(48), reason: '$t tap target');
      }
      await tester.tap(find.text('Before'));
      await tester.pumpAndSettle();
      expect(photo, findsOneWidget);
      await tester.tap(find.text('After'));
      await tester.pumpAndSettle();
      expect(photo, findsNothing);
    });

    testWidgets('a failed photo fetch shows the render only', (tester) async {
      _png = null;
      await open(tester, design(id: 'd1', photo: 'https://x/room.jpg'));
      expect(find.text('Before'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

List<DesignRating> _rated = [];
Uint8List? _png;
bool _rateThrows = false;
int _savedCount = 0;
Completer<void>? _saveGate;

class _RateStorage extends StorageService {
  _RateStorage(this.base) : super(AuthService());
  final DesignReport base;
  @override
  Future<DesignReport> rateDesign(String id, DesignRating r) async {
    if (_rateThrows) throw Exception('boom');
    _rated.add(r);
    return DesignReport.fromJson({...base.toJson(), '_id': id}).copyWith(rating: r);
  }

  @override
  Future<DesignReport> saveDesign(DesignReport r) async {
    _savedCount++;
    await _saveGate?.future;
    return DesignReport.fromJson({...r.toJson(), '_id': 'saved-1'});
  }

  @override
  Future<Uint8List?> fetchOwnImage(String url) async => _png;
}

// Run 9 (farid): the Notes tab showed the photo analysis as one raw block.
void groupAnalysisChecks() {
  test('groupAnalysis groups lines by their label, in order', () {
    final g = groupAnalysis('Room: Small bedroom.\n'
        'Fixed features: A door on the right.\n'
        'Fixed features: White skirting boards.\n'
        '\n'
        '- Lighting: One ceiling lamp.\n'
        'It looks dim.');
    expect(g.map((e) => e.$1), ['Room', 'Fixed features', 'Lighting']);
    expect(g[1].$2, ['A door on the right.', 'White skirting boards.']);
    expect(g[2].$2, ['One ceiling lamp.', 'It looks dim.']);
    final plain = groupAnalysis('Just one plain sentence.');
    expect(plain.single.$1, '');
    expect(plain.single.$2, ['Just one plain sentence.']);
  });

  // Run 24 (AE): the picture failed. The result says so and offers one retry.
  for (final works in [true, false]) {
    testWidgets('failed picture: card, one Try again (${works ? 'works' : 'fails again'})', (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final flow = _FailedRender(works)
        ..viewReport(const DesignReport(
          localId: '1',
          title: 'T',
          roomType: 'Bedroom',
          style: 'Modern',
          description: '',
          dimensions: RoomDimensions(lengthM: 4, widthM: 3, heightM: 2.8),
          vlmAnalysis: '',
          layoutRecommendations: [],
          colorPalette: [],
          decorationIdeas: [],
          furniture: [],
        ));
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<DesignFlowProvider>.value(value: flow),
          ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ],
        child: const MaterialApp(home: ReportScreen()),
      ));
      await tester.pump();
      expect(find.text("The room picture didn't load"), findsOneWidget);
      expect(find.text('No design used yet. It counts once the picture works.'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.text('Try again'), findsNothing);
      if (works) {
        expect(find.textContaining("didn't load"), findsNothing);
        await tester.pump(const Duration(seconds: 1)); // the picture's fade-in
      } else {
        expect(find.text("The picture still didn't load"), findsOneWidget);
        expect(find.text("This design won't count. Your plan and furniture are below."), findsOneWidget);
      }
    });
  }

  // Run 24 (aminah, Nexus 5, text ×1.3): hex codes wrapped five to a row.
  for (final scale in [1.0, 1.3]) {
    testWidgets('palette hex codes stay on one line at text ×$scale', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const palette = [
        ColorSwatchEntry(name: 'Warm linen', hex: '#F1E8D8'),
        ColorSwatchEntry(name: 'Oak', hex: '#B08D5E'),
        ColorSwatchEntry(name: 'Sage', hex: '#9CAF88'),
        ColorSwatchEntry(name: 'Clay', hex: '#A84E2A'),
        ColorSwatchEntry(name: 'Charcoal', hex: '#3B3B3B'),
      ];
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(360, 640), textScaler: TextScaler.linear(scale)),
          child: const Scaffold(body: Padding(padding: EdgeInsets.all(20), child: ColorPaletteStrip(palette: palette))),
        ),
      ));
      final line = 12 * scale * 1.6;
      for (final c in palette) {
        expect(tester.getSize(find.text(c.hex)).height, lessThan(line), reason: c.hex);
      }
    });
  }
}
