import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/pdf_preview_screen.dart';
import 'package:forgeroom/screens/report_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/utils/price_format.dart';
import 'package:forgeroom/utils/theme.dart';

void main() {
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

  testWidgets('before photo covers only its side of the split', (tester) async {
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
    final clip = tester.getSize(find.ancestor(of: photo, matching: find.byType(ClipRect)).first);
    final frame = tester.getSize(find.ancestor(of: photo, matching: find.byType(AspectRatio)).first);
    expect(clip.width, closeTo(frame.width / 2, 1)); // split starts at 50%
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

  testWidgets('the Share icon opens the PDF preview', (tester) async {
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
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
  });
}
