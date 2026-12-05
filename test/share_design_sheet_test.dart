import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/widgets/forge_button.dart';
import 'package:forgeroom/widgets/share_design_sheet.dart';

void main() {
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
}
