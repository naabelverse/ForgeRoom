import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/system_screen.dart';
import 'package:forgeroom/admin/screens/usage_screen.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

void main() {
  dotenv.testLoad();

  testWidgets('system screen shows key status and expiry countdown', (tester) async {
    final client = MockClient((req) async => jsonResponse({
          'db': 'connected',
          'uptimeSec': 93784,
          'version': '1.0.0',
          'keys': {'anthropic': true, 'openai': false, 'rapid': true, 'resend': true, 'google': true},
          'bayarcash': 'not configured',
          'keyExpires': '2027-01-31',
          'counts': {'users': 128, 'designs': 342, 'images': 210, 'feedback': 57, 'announcements': 4, 'ikeaCache': 31},
        }));
    await pumpAdmin(tester, client, SystemScreen(now: DateTime(2026, 11, 29)));

    expect(find.text('Not configured'), findsOneWidget); // OpenAI
    expect(find.text('Configured'), findsNWidgets(4));
    expect(find.textContaining('63 days'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('1 d 2 h'), findsOneWidget); // uptime
    expect(find.text('Bayarcash: not configured'), findsOneWidget);
  });

  testWidgets('usage page says its counts are not reconciled with design counts', (tester) async {
    final client = MockClient((req) async => jsonResponse({
          'month': '2026-11',
          'byKind': {'vlm': 3, 'llm': 3, 'image': 1, 'ikea': 4},
          'okRate': 100,
          'avgMs': 2400,
          'cost': 0.15,
          'tokens': {'input': 1000, 'output': 500},
          'ikea': {'used': 4, 'cached': 2, 'quota': 250},
          'recent': [],
          'backfilledCount': 0,
        }));
    await pumpAdmin(tester, client, UsageScreen(now: DateTime(2026, 11, 29)));

    expect(find.textContaining("aren't reconciled with the design and user counts"), findsOneWidget);
  });
}
