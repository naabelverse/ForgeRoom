import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/screens/pdf_preview_screen.dart';
import 'package:forgeroom/services/event_log.dart';
import 'package:forgeroom/utils/design_share_text.dart';

const _report = DesignReport(
  title: 'Calm Japandi living room',
  roomType: 'Living room',
  style: 'Japandi',
  description: '',
  dimensions: RoomDimensions(lengthM: 4.2, widthM: 3.6, heightM: 2.8),
  vlmAnalysis: '',
  layoutRecommendations: ['Float the sofa.'],
  colorPalette: [ColorSwatchEntry(name: 'Clay', hex: '#A84E2A')],
  decorationIdeas: ['Linen curtains.'],
  furniture: [
    FurnitureProduct(name: 'LISABO coffee table', retailer: 'IKEA', price: 'RM 449'),
  ],
);

void main() {
  tearDown(EventLog.reset);

  testWidgets('Download records pdf_download', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: PdfPreviewScreen(report: _report, previewOverride: SizedBox()),
    ));
    await tester.tap(find.text('Download'));
    await tester.pump();
    expect(EventLog.pending.first,
        {'type': 'pdf_download', 'label': 'Calm Japandi living room'});
  });

  testWidgets('As text records share_text with the design id', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'), (_) async => null);
    await tester.pumpWidget(const MaterialApp(
      home: PdfPreviewScreen(
          report: _report, previewOverride: SizedBox()),
    ));
    await tester.tap(find.text('Share as text'));
    await tester.pump();
    expect(EventLog.pending.first['type'], 'share_text');
    expect(EventLog.pending.first['label'], 'Calm Japandi living room');
  });

  group('fetchRender', () {
    test('404 gives null', () async {
      final c = MockClient((_) async => http.Response('', 404));
      expect(await fetchRender('https://x/y.png', client: c), isNull);
    });
    test('exception gives null', () async {
      final c = MockClient((_) async => throw Exception('offline'));
      expect(await fetchRender('https://x/y.png', client: c), isNull);
    });
    test('200 gives the bytes', () async {
      final c = MockClient((_) async => http.Response.bytes([1, 2, 3], 200));
      expect(await fetchRender('https://x/y.png', client: c), [1, 2, 3]);
    });
    test('null or empty url makes no request', () async {
      var calls = 0;
      final c = MockClient((_) async {
        calls++;
        return http.Response('', 200);
      });
      expect(await fetchRender(null, client: c), isNull);
      expect(await fetchRender('', client: c), isNull);
      expect(calls, 0);
    });
  });

  test('designShareText keeps the plain-text share', () {
    final t = designShareText(_report);
    expect(t, startsWith('ForgeRoom — Calm Japandi living room'));
    expect(t, contains('FURNITURE SUGGESTIONS'));
  });

  testWidgets('buttons are real tappable controls for screen readers',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
      home: PdfPreviewScreen(report: _report, previewOverride: SizedBox()),
    ));
    expect(find.text('PDF preview'), findsOneWidget);
    for (final label in ['Download', 'Share', 'Share as text']) {
      final f = find.bySemanticsLabel(label);
      expect(f, findsOneWidget, reason: label);
      expect(tester.getSemantics(f), isSemantics(hasTapAction: true),
          reason: label);
    }
    handle.dispose();
  });
}
