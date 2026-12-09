import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/support_screen.dart';
import 'package:forgeroom/admin/widgets/admin_table.dart';
import 'package:forgeroom/admin/widgets/admin_widgets.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

Map<String, dynamic> msg({String? resolvedAt}) => {
      '_id': 'm1',
      'topic': 'bug',
      'message': 'Render failed',
      'emailed': false,
      'resolvedAt': resolvedAt,
      'userId': {'name': 'Aina Rahman', 'email': 'aina@example.com'},
      'createdAt': '2026-12-01T08:00:00.000Z',
    };

void main() {
  dotenv.testLoad();

  testWidgets('Support header has a CSV export button', (tester) async {
    final client = MockClient((req) async => jsonResponse({'items': [], 'total': 0, 'page': 1, 'limit': 20}));
    await pumpAdmin(tester, client, const SupportScreen());
    expect(find.byType(ExportButton), findsOneWidget);
  });

  testWidgets('lists open messages and marks one resolved', (tester) async {
    final calls = <String>[];
    final backend = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.method == 'GET' ? req.url.query : req.body}');
      if (req.method == 'GET') return jsonResponse({'items': [msg()], 'total': 1, 'page': 1, 'limit': 20});
      return jsonResponse({'message': msg(resolvedAt: '2026-12-01T09:00:00.000Z')});
    });
    await pumpAdmin(tester, backend, const SupportScreen());

    expect(calls.first, contains('resolved=false')); // opens on Open messages
    expect(find.text('Open'), findsWidgets);

    await tester.tap(find.byKey(const Key('row-m1')));
    await tester.pumpAndSettle();
    expect(find.text('No, email failed: only here'), findsOneWidget);
    expect(find.text('Aina Rahman · aina@example.com'), findsOneWidget);

    await tester.tap(find.text('Mark resolved'));
    await tester.pumpAndSettle();
    expect(calls, contains('PATCH /api/admin/support/m1 {"resolved":true}'));
    expect(find.text('Reopen'), findsOneWidget);
  });

  testWidgets('a reply is posted, shown in the thread, and can resolve', (tester) async {
    final calls = <String>[];
    final backend = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.method == 'GET' ? req.url.query : req.body}');
      if (req.method == 'GET') return jsonResponse({'items': [msg()], 'total': 1, 'page': 1, 'limit': 20});
      return jsonResponse({
        'message': {
          ...msg(resolvedAt: '2026-12-01T09:00:00.000Z'),
          'replies': [
            {'text': 'Fixed now, sorry!', 'adminId': {'name': 'Naabel'}, 'sentAt': '2026-12-01T09:00:00.000Z'}
          ],
        }
      }, 201);
    });
    await pumpAdmin(tester, backend, const SupportScreen());
    await tester.tap(find.byKey(const Key('row-m1')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send and resolve'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('POST')), isEmpty); // empty reply: nothing sent

    await tester.enterText(find.widgetWithText(TextField, 'Your reply'), 'Fixed now, sorry!');
    await tester.tap(find.text('Send and resolve'));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /api/admin/support/m1/reply {"text":"Fixed now, sorry!","resolve":true}'));
    expect(find.textContaining('Replied by Naabel'), findsOneWidget);
    expect(find.text('Reopen'), findsOneWidget);
    expect(find.text('Send and resolve'), findsNothing); // resolved now
  });

  testWidgets('a double click on Send only posts one reply (BG)', (tester) async {
    final calls = <String>[];
    final backend = MockClient((req) async {
      calls.add('${req.method} ${req.url.path}');
      if (req.method == 'GET') return jsonResponse({'items': [msg()], 'total': 1, 'page': 1, 'limit': 20});
      return jsonResponse({'message': {...msg(), 'replies': []}}, 201);
    });
    await pumpAdmin(tester, backend, const SupportScreen());
    await tester.tap(find.byKey(const Key('row-m1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Your reply'), 'One reply only');
    // A browser double click fires the handler twice before the rebuild that disables the button.
    final send = tester.widget<PillButton>(find.widgetWithText(PillButton, 'Send only')).onPressed!;
    send();
    send();
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('POST')).length, 1);
  });
}
