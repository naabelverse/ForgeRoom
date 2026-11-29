import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/system_screen.dart';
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
          'keyExpires': '2027-01-31',
          'counts': {'users': 128, 'designs': 342, 'images': 210, 'feedback': 57, 'announcements': 4, 'ikeaCache': 31},
        }));
    await pumpAdmin(tester, client, SystemScreen(now: DateTime(2026, 11, 29)));

    expect(find.text('Not configured'), findsOneWidget); // OpenAI
    expect(find.text('Configured'), findsNWidgets(4));
    expect(find.textContaining('63 days'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('1 d 2 h'), findsOneWidget); // uptime
  });
}
