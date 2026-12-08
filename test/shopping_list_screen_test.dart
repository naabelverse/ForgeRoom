import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/services/event_log.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/shopping_list_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _design(String id, String title, List<List<Object>> pieces) => {
      '_id': id,
      'title': title,
      'roomType': 'Living room',
      'style': 'Modern',
      'furniture': [
        for (final p in pieces)
          {'name': p[0], 'price': p[1], 'retailer': 'IKEA', 'bought': p[2]},
      ],
    };

final _designs = {
  'designs': [
    _design('a', 'Living room', [
      ['Sofa', 'RM 499', false],
      ['Rug', 'RM 149', true],
    ]),
    _design('b', 'Office', [
      ['Shelf', 'RM 199', false],
    ]),
  ],
};

http.Client _mock({int patch = 200, Map<String, dynamic>? list}) => MockClient((req) async {
      if (req.method == 'PATCH') return http.Response('{"design":{}}', patch);
      return http.Response(jsonEncode(list ?? _designs), 200);
    });

Future<void> _open(WidgetTester tester, {VoidCallback? onStart}) async {
  dotenv.testLoad(fileInput: '');
  SharedPreferences.setMockInitialValues({});
  final auth = AuthService();
  await auth.loadSession();
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider(
    create: (_) => DesignFlowProvider(auth: auth),
    child: const MaterialApp(home: Scaffold(body: Text('home'))),
  ));
  Navigator.of(tester.element(find.text('home')))
      .push(MaterialPageRoute<void>(builder: (_) => ShoppingListScreen(onStartDesign: onStart)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows counts, groups and Left to spend', (tester) async {
    EventLog.reset();
    await http.runWithClient(() async {
      await _open(tester);
      expect(find.text('To buy · 2'), findsOneWidget);
      expect(find.text('Bought · 1'), findsOneWidget);
      expect(find.text('Living room'), findsOneWidget);
      expect(find.text('Office'), findsOneWidget);
      expect(find.text('1 of 2 bought · RM 499 to go'), findsOneWidget);
      expect(find.text('Left to spend'), findsOneWidget);
      expect(find.text('RM 698'), findsOneWidget);
      expect(EventLog.pending.map((e) => e['type']), contains('shopping_list_open'));
      expect(tester.takeException(), isNull);
    }, () => _mock());
  });

  testWidgets('Bought moves a piece to the Bought tab', (tester) async {
    await http.runWithClient(() async {
      await _open(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Bought').first);
      await tester.pumpAndSettle();
      expect(find.text('To buy · 1'), findsOneWidget);
      expect(find.text('Bought · 2'), findsOneWidget);
    }, () => _mock());
  });

  testWidgets('a failed save reverts and shows a SnackBar', (tester) async {
    await http.runWithClient(() async {
      await _open(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Bought').first);
      await tester.pump();
      await tester.pump();
      expect(find.text('To buy · 2'), findsOneWidget);
      expect(find.text("Couldn't save. Try again."), findsOneWidget);
    }, () => _mock(patch: 500));
  });

  testWidgets('empty list shows Nothing left to buy', (tester) async {
    await http.runWithClient(() async {
      await _open(tester);
      expect(find.text('Nothing left to buy'), findsOneWidget);
      expect(find.text('Start a design'), findsOneWidget);
    }, () => _mock(list: {'designs': []}));
  });

  testWidgets('Start a design pops home and runs the callback', (tester) async {
    var started = false;
    await http.runWithClient(() async {
      await _open(tester, onStart: () => started = true);
      await tester.tap(find.text('Start a design'));
      await tester.pumpAndSettle();
      expect(started, isTrue);
      expect(find.text('home'), findsOneWidget);
    }, () => _mock(list: {'designs': []}));
  });

  testWidgets('tabs and buttons are real controls for screen readers', (tester) async {
    final handle = tester.ensureSemantics();
    await http.runWithClient(() async {
      await _open(tester);
      for (final label in ['To buy · 2', 'Bought · 1']) {
        final f = find.bySemanticsLabel(label);
        expect(f, findsOneWidget, reason: label);
        expect(tester.getSemantics(f), isSemantics(hasTapAction: true), reason: label);
      }
      expect(tester.getSemantics(find.bySemanticsLabel('To buy · 2')), isSemantics(isSelected: true, hasTapAction: true));
      expect(tester.getSemantics(find.bySemanticsLabel('Bought · 1')), isSemantics(isSelected: false, hasTapAction: true));
      final b = find.bySemanticsLabel('Mark Sofa bought');
      expect(b, findsOneWidget);
      expect(tester.getSemantics(b), isSemantics(hasTapAction: true));
    }, () => _mock());
    handle.dispose();
  });
}
