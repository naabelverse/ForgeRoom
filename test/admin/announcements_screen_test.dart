import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/announcements_screen.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

void main() {
  dotenv.testLoad();

  testWidgets('announcement form blocks an empty title', (tester) async {
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      if (req.method == 'GET') return jsonResponse({'items': [], 'total': 0, 'page': 1, 'limit': 20});
      return jsonResponse({
        'announcement': {'_id': 'a1'}
      }, 201);
    });
    await pumpAdmin(tester, client, const AnnouncementsScreen());

    await tester.tap(find.text('New announcement'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('announcement-body')), 'Fresh report layout.');
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();

    expect(find.text('Add a title.'), findsOneWidget);
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);

    await tester.enterText(find.byKey(const Key('announcement-title')), 'New look');
    await tester.tap(find.text('Publish'));
    await tester.pumpAndSettle();

    expect(
      calls,
      contains(
          'POST /api/admin/announcements {"type":"app_update","title":"New look","body":"Fresh report layout.","active":true}'),
    );
  });

  testWidgets('startNew opens with the New announcement form showing (Overview shortcut)', (tester) async {
    final client = MockClient((req) async => jsonResponse({'items': [], 'total': 0, 'page': 1, 'limit': 20}));
    await pumpAdmin(tester, client, const AnnouncementsScreen(startNew: true));
    expect(find.byKey(const Key('announcement-title')), findsOneWidget);
    expect(find.text('Publish'), findsOneWidget);
  });
}
