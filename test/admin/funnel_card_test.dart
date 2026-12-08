import 'dart:async';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/widgets/charts.dart';
import 'package:forgeroom/admin/widgets/funnel_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

Map<String, dynamic> funnel({int gifted = 2}) => {
      'month': '2026-12',
      'steps': {'signedUp': 42, 'firstDesign': 31, 'secondDesign': 18, 'pro': 3},
      'gifted': gifted,
      'trend': [
        for (final m in ['2026-07', '2026-08', '2026-09', '2026-10', '2026-11', '2026-12'])
          {'month': m, 'signedUp': m == '2026-11' ? 20 : 0, 'pro': m == '2026-11' ? 2 : 0},
      ],
    };

void main() {
  dotenv.testLoad();
  final now = DateTime(2026, 12, 8);

  testWidgets('funnel card shows four bars, the gift line and the trend', (tester) async {
    await pumpAdmin(tester, MockClient((req) async => jsonResponse(funnel())), FunnelCard(now: now));
    for (final t in ['Sign-up → Pro', '42', '31', '18', '3']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('+ 2 more got Pro as a gift from an admin (not counted)'), findsOneWidget);
    expect(find.text('Sign-up → Pro %, last 6 months'), findsOneWidget);
    expect(find.byType(Sparkline), findsOneWidget);
  });

  testWidgets('funnel card hides the gift line at 0', (tester) async {
    await pumpAdmin(tester, MockClient((req) async => jsonResponse(funnel(gifted: 0))), FunnelCard(now: now));
    expect(find.textContaining('got Pro as a gift'), findsNothing);
  });

  testWidgets('funnel card copes with an empty cohort', (tester) async {
    final empty = funnel()
      ..['steps'] = {'signedUp': 0, 'firstDesign': 0, 'secondDesign': 0, 'pro': 0}
      ..['trend'] = [
        for (var i = 7; i <= 12; i++) {'month': '2026-$i', 'signedUp': 0, 'pro': 0},
      ];
    await pumpAdmin(tester, MockClient((req) async => jsonResponse(empty)), FunnelCard(now: now));
    expect(find.text('Sign-up → Pro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('funnel card asks for the previous month', (tester) async {
    final months = <String?>[];
    final client = MockClient((req) async {
      months.add(req.url.queryParameters['month']);
      return jsonResponse(funnel());
    });
    await pumpAdmin(tester, client, FunnelCard(now: now));
    expect(months.last, '2026-12');
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(months.last, '2026-11');
  });

  testWidgets('funnel card shows an error with Retry and no bars', (tester) async {
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      return calls == 1 ? http.Response('{"error":"Database unavailable"}', 500) : jsonResponse(funnel());
    });
    await pumpAdmin(tester, client, FunnelCard(now: now));
    expect(find.text('Database unavailable'), findsOneWidget);
    expect(find.text('42'), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
    expect(find.text('Database unavailable'), findsNothing);
  });

  testWidgets('funnel card ignores a stale response', (tester) async {
    final slow = Completer<http.Response>();
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      if (calls == 2) return slow.future; // November, finishes last
      final fx = funnel();
      if (calls == 3) (fx['steps'] as Map)['signedUp'] = 7; // October
      return jsonResponse(fx);
    });
    await pumpAdmin(tester, client, FunnelCard(now: now));
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);
    slow.complete(jsonResponse(funnel()));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);
    expect(find.text('42'), findsNothing);
  });
}
