import 'dart:ui' show SemanticsFlag;

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/services/event_log.dart';
import 'package:forgeroom/widgets/product_card.dart';

void main() {
  tearDown(EventLog.reset);

  testWidgets('tapping a product records ikea_tap', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (_) async => false);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: ProductCard(
          product: FurnitureProduct(
            name: 'LISABO coffee table',
            retailer: 'IKEA',
            retailerLink: 'https://www.ikea.com/my/en/p/x',
          ),
        ),
      ),
    ));
    await tester.tap(find.text('LISABO coffee table'));
    await tester.pump();
    expect(EventLog.pending.single,
        {'type': 'ikea_tap', 'label': 'LISABO coffee table'});
  });

  // Tester finding BI: the card's merged label hid the Swap button from screen readers.
  testWidgets('Swap is a reachable button and the card keeps its label', (tester) async {
    final handle = tester.ensureSemantics();
    var swapped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ProductCard(
          product: const FurnitureProduct(
            name: 'LISABO coffee table',
            retailer: 'IKEA',
            retailerLink: 'https://www.ikea.com/my/en/p/x',
          ),
          onSwap: () => swapped++,
        ),
      ),
    ));
    expect(find.bySemanticsLabel(RegExp(r'^LISABO coffee table, IKEA')), findsOneWidget);
    final swap = find.bySemanticsLabel('Swap');
    expect(swap, findsOneWidget);
    expect(tester.getSemantics(swap).getSemanticsData().hasFlag(SemanticsFlag.isButton), isTrue);
    tester.semantics.tap(find.semantics.byLabel('Swap'));
    await tester.pump();
    expect(swapped, 1);
    handle.dispose();
  });
}
