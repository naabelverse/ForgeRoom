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
}
