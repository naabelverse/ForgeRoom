import 'package:flutter/widgets.dart' show Key;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/ikea_cache_screen.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

void main() {
  dotenv.testLoad();

  final usage = {
    'ikea': {'used': 38, 'cached': 61, 'quota': 250},
  };
  Map<String, dynamic> item(String k, List<Map<String, String>> products) => {
        'keyword': k,
        'products': products,
        'productCount': products.length,
        'cachedAt': '2026-12-08T02:00:00.000Z',
        'expiresAt': '2026-12-09T02:00:00.000Z',
      };
  final sofa = item('sofa', [
    {'name': 'KIVIK', 'image': '', 'price': 'RM1299', 'url': 'u'},
    {'name': 'EKTORP', 'image': '', 'price': 'RM899', 'url': 'u'},
  ]);

  testWidgets('ikea cache page shows tiles, rows and products', (tester) async {
    final client = MockClient((req) async => req.url.path.endsWith('/usage')
        ? jsonResponse(usage)
        : jsonResponse({
            'items': [sofa, item('rug', [])]
          }));
    await pumpAdmin(
        tester, client, IkeaCacheScreen(now: DateTime(2026, 12, 8)));

    expect(find.text('38 / 250'), findsOneWidget);
    expect(find.text('61'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const Key('tile-Saved words')),
            matching: find.text('2')),
        findsOneWidget);
    await tester.tap(find.text('sofa'));
    await tester.pumpAndSettle();
    expect(find.text('RM 1,299'), findsOneWidget);
    await tester.tap(find.text('rug'));
    await tester.pumpAndSettle();
    expect(find.text('No IKEA results; the app shows a search link instead.'),
        findsOneWidget);
  });

  testWidgets('ikea cache page shows the empty state', (tester) async {
    final client = MockClient((req) async => req.url.path.endsWith('/usage')
        ? jsonResponse(usage)
        : jsonResponse({'items': []}));
    await pumpAdmin(
        tester, client, IkeaCacheScreen(now: DateTime(2026, 12, 8)));
    expect(
        find.text(
            'No saved searches. Each IKEA search is saved here for 24 hours.'),
        findsOneWidget);
  });

  testWidgets('clearing a word asks first and sends its encoded path',
      (tester) async {
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add('${req.method} ${req.url.path}');
      if (req.url.path.endsWith('/usage')) return jsonResponse(usage);
      if (req.method == 'DELETE') return jsonResponse({'ok': true});
      return jsonResponse({
        'items': [item('coffee table', [])]
      });
    });
    await pumpAdmin(
        tester, client, IkeaCacheScreen(now: DateTime(2026, 12, 8)));
    await tester.tap(find.byKey(const Key('clear-coffee table')));
    await tester.pumpAndSettle();
    expect(find.textContaining('uses 1 of the 212 searches left this month'),
        findsOneWidget);
    expect(calls.any((c) => c.startsWith('DELETE')), isFalse);
    await tester.tap(find.text('Clear').last);
    await tester.pumpAndSettle();
    expect(calls, contains('DELETE /api/admin/ikea-cache/coffee%20table'));
  });

  testWidgets('clear all uses the spec sentence and sends DELETE', (tester) async {
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add('${req.method} ${req.url.path}');
      if (req.url.path.endsWith('/usage')) return jsonResponse(usage);
      if (req.method == 'DELETE') return jsonResponse({'ok': true, 'cleared': 2});
      return jsonResponse({'items': [sofa, item('rug', [])]});
    });
    await pumpAdmin(tester, client, IkeaCacheScreen(now: DateTime(2026, 12, 8)));
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('The next search for each word calls IKEA again and uses 1 of the 212 searches left this month.'),
        findsOneWidget);
    await tester.tap(find.text('Clear all').last);
    await tester.pumpAndSettle();
    expect(calls, contains('DELETE /api/admin/ikea-cache'));
  });

  testWidgets('a failed clear (404) reloads the list', (tester) async {
    var gets = 0;
    final client = MockClient((req) async {
      if (req.url.path.endsWith('/usage')) return jsonResponse(usage);
      if (req.method == 'DELETE') return jsonResponse({'error': 'gone'}, 404);
      gets++;
      return jsonResponse({'items': [item('rug', [])]});
    });
    await pumpAdmin(tester, client, IkeaCacheScreen(now: DateTime(2026, 12, 8)));
    await tester.tap(find.byKey(const Key('clear-rug')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear').last);
    await tester.pumpAndSettle();
    expect(gets, 2);
  });

  test('expiresText', () {
    final now = DateTime(2026, 12, 8, 12);
    expect(expiresText(now.add(const Duration(hours: 21, minutes: 10)), now),
        'in 21 h');
    expect(expiresText(now.add(const Duration(minutes: 40)), now), 'in 40 min');
    expect(
        expiresText(now.subtract(const Duration(minutes: 5)), now), 'expiring');
  });
}
