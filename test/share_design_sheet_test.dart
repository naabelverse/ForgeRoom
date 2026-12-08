import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/services/event_log.dart';
import 'package:forgeroom/widgets/forge_button.dart';
import 'package:forgeroom/widgets/share_design_sheet.dart';

void main() {
  tearDown(EventLog.reset);

  final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');
  const report = DesignReport(
    title: 'Warm Japandi living room',
    roomType: 'Living room',
    style: 'Japandi',
    description: '',
    dimensions: RoomDimensions(lengthM: 4, widthM: 3, heightM: 2.7),
    vlmAnalysis: '',
    layoutRecommendations: [],
    colorPalette: [ColorSwatchEntry(name: 'Clay', hex: '#A84E2A')],
    decorationIdeas: [],
    furniture: [],
  );

  Future<void> pumpSheet(WidgetTester tester, {Uint8List? before}) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ShareDesignSheet(
              report: report, before: before, render: Future.value(png)),
        ),
      ));
      // Lets the photos decode for real before the frame is checked.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
  }

  bool shareImageEnabled(WidgetTester tester) =>
      tester
          .widget<ForgeButton>(find.widgetWithText(ForgeButton, 'Share image'))
          .onPressed !=
      null;

  for (final c in [
    ('As text', 'share_text'),
    ('Share image', 'share_image'),
    ('PDF plan', 'share_pdf'),
  ]) {
    testWidgets('${c.$1} records ${c.$2}', (tester) async {
      for (final ch in ['dev.fluttercommunity.plus/share', 'plugins.flutter.io/url_launcher']) {
        tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(MethodChannel(ch), (_) async => null);
      }
      await pumpSheet(tester);
      await tester.tap(find.text(c.$1));
      await tester.pump();
      expect(EventLog.pending.first,
          {'type': c.$2, 'label': 'Warm Japandi living room'});
    });
  }

  testWidgets('with the room photo the card is Before | After', (tester) async {
    await pumpSheet(tester, before: png);
    expect(find.text('Before'), findsOneWidget);
    expect(find.text('After'), findsOneWidget);
    expect(find.text('Warm Japandi living room'), findsOneWidget);
    expect(find.text('Made with ForgeRoom'), findsOneWidget);
    expect(shareImageEnabled(tester), isTrue);
  });

  testWidgets('without the room photo the card shows the render alone',
      (tester) async {
    await pumpSheet(tester);
    expect(find.text('Before'), findsNothing);
    expect(find.text('After'), findsNothing);
    expect(find.text('Made with ForgeRoom'), findsOneWidget);
    expect(shareImageEnabled(tester), isTrue);
  });

  testWidgets('the Close button closes the sheet (run 27)', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) =>
                ShareDesignSheet(report: report, render: Future.value(png)),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Share your design'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Share your design'), findsNothing);
  });

  testWidgets('the card draws a dot for every palette colour (run 27)',
      (tester) async {
    const hexes = ['#36393D', '#1C1C1E', '#E8DCC3', '#B8AC9B', '#A67B5B', '#A9ADB1', '#9B3B2E'];
    final seven = DesignReport(
      title: report.title,
      roomType: report.roomType,
      style: report.style,
      description: '',
      dimensions: report.dimensions,
      vlmAnalysis: '',
      layoutRecommendations: const [],
      colorPalette: [for (final h in hexes) ColorSwatchEntry(name: h, hex: h)],
      decorationIdeas: const [],
      furniture: const [],
    );
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ShareDesignSheet(report: seven, render: Future.value(png))),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    final dotColours = tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .where((d) => d.shape == BoxShape.circle)
        .map((d) => d.color)
        .toList();
    expect(dotColours, [for (final c in seven.colorPalette) c.color]);
  });

  // Runs 10-15: a bare spinner for several seconds read as "stuck".
  testWidgets('while the render loads the sheet says so', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: ShareDesignSheet(
              report: report, render: Completer<Uint8List?>().future)),
    ));
    await tester.pump();
    expect(find.text('Loading picture…'), findsOneWidget);
    expect(shareImageEnabled(tester), isFalse);
  });

  // AX (run 21 farid): the 160 dp placeholder grew into the full card when the
  // render arrived, so the buttons under it jumped.
  testWidgets('the buttons stay put when the render arrives', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final render = Completer<Uint8List?>();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
          body: ShareDesignSheet(
              report: report, before: png, render: render.future)),
    ));
    await tester.pump();
    final loading = tester.getTopLeft(find.text('PDF plan'));
    await tester.runAsync(() async {
      render.complete(png);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.text('Loading picture…'), findsNothing);
    expect(tester.getTopLeft(find.text('PDF plan')), loading);
  });
}
