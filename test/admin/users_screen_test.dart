import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/users_screen.dart';
import 'package:forgeroom/admin/widgets/admin_table.dart';
import 'package:forgeroom/admin/widgets/admin_widgets.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

Map<String, dynamic> aina({String status = 'active'}) => {
      '_id': 'u1',
      'name': 'Aina Rahman',
      'email': 'aina@example.com',
      'role': 'user',
      'status': status,
      'designCount': 3,
      'proUntil': null,
      'createdAt': '2026-10-02T08:00:00.000Z',
      'lastActiveAt': DateTime.now().subtract(const Duration(days: 20)).toUtc().toIso8601String(),
      'lastPlatform': 'android',
      'lastAppVersion': '1.0.1+2',
    };

/// A fake backend for the users routes that records every call.
MockClient usersBackend(List<String> calls) => MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      final path = req.url.path;
      if (req.method == 'GET' && path == '/api/admin/users') {
        return jsonResponse({
          'items': [aina()],
          'total': 1,
          'page': 1,
          'limit': 20
        });
      }
      if (req.method == 'GET' && path == '/api/admin/users/u1') {
        return jsonResponse({
          'user': aina(),
          'designs': [],
          'feedback': [],
          'billing': {'plan': 'free', 'quota': 3, 'used': 1, 'remaining': 2, 'proUntil': null},
          'payments': [
            {
              'orderNumber': 'FR-1',
              'amount': 19,
              'status': 'paid',
              'source': 'bayarcash',
              'createdAt': '2026-11-02T08:00:00.000Z'
            }
          ],
          'recentActivity': [
            {
              'type': 'pdf_download',
              'createdAt': DateTime.now().subtract(const Duration(hours: 1)).toUtc().toIso8601String()
            }
          ],
          'failedLogins30d': 2,
        });
      }
      if (req.method == 'POST' && path == '/api/admin/users/u1/pro') {
        return jsonResponse({'payment': {}, 'billing': {}}, 201);
      }
      if (req.method == 'POST' && path == '/api/admin/users/u1/bonus') {
        return jsonResponse({
          'billing': {'plan': 'free', 'quota': 4, 'bonus': 1, 'used': 1, 'remaining': 3, 'proUntil': null}
        }, 201);
      }
      if (req.method == 'PATCH' && path == '/api/admin/users/u1') {
        return jsonResponse({'user': aina(status: 'suspended')});
      }
      if (req.method == 'DELETE') return jsonResponse({'ok': true});
      return jsonResponse({'error': 'Not found'}, 404);
    });

void main() {
  dotenv.testLoad();

  testWidgets('plan column shows Free, Pro until and Admin', (tester) async {
    final future = DateTime.now().add(const Duration(days: 10)).toUtc().toIso8601String();
    final client = MockClient((req) async => jsonResponse({
          'items': [
            aina(),
            {...aina(), '_id': 'u2', 'name': 'Pro Person', 'proUntil': future},
            {...aina(), '_id': 'u3', 'name': 'Root', 'role': 'admin', 'avatarUrl': 'https://x/p.png'},
          ],
          'total': 3,
          'page': 1,
          'limit': 20
        }));
    await pumpAdmin(tester, client, const UsersScreen());
    expect(find.text('Free'), findsOneWidget);
    expect(find.textContaining('Pro until'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget); // Plan (no Role column)
    expect(find.text('ROLE'), findsNothing);
    expect(find.byType(Image), findsOneWidget); // only Root has a photo; the rest show initials
    // Every column but Name is centred: each header sits over the middle of its values.
    // No Sign-in column: Name needs the room (BC); the detail panel shows the method.
    expect(find.text('SIGN-IN'), findsNothing);
    for (final (header, cell) in [
      ('DESIGNS', '3'),
      ('JOINED', '2 Oct 2026'),
      ('PLAN', 'Free'),
      ('STATUS', 'Active'),
    ]) {
      expect(tester.getCenter(find.text(header)).dx, closeTo(tester.getCenter(find.text(cell).first).dx, 0.5),
          reason: header);
    }
    // NAME sits left, over the avatars, like its cells (a centred header floated over nothing).
    expect(tester.getTopLeft(find.text('NAME')).dx, closeTo(tester.getTopLeft(find.byType(UserAvatar).first).dx, 0.5));
    // The centred Designs column keeps a gap before Joined (was "DESIGNSJOINED").
    expect(tester.getTopLeft(find.text('JOINED')).dx - tester.getTopRight(find.text('DESIGNS')).dx,
        greaterThanOrEqualTo(12));
  });

  testWidgets('last active column shows time ago and a quiet mark after 14 days', (tester) async {
    await pumpAdmin(tester, usersBackend([]), const UsersScreen());
    expect(find.text('LAST ACTIVE'), findsOneWidget);
    expect(find.textContaining('quiet'), findsOneWidget);
    final now = DateTime.now();
    String ago(int d) => now.subtract(Duration(days: d)).toUtc().toIso8601String();
    expect(isQuiet({'lastActiveAt': ago(14)}, now), isTrue);
    expect(isQuiet({'lastActiveAt': ago(13)}, now), isFalse);
    expect(isQuiet({'lastActiveAt': null}, now), isFalse);
  });

  testWidgets('the panel shows last active, platform, wrong passwords and recent activity', (tester) async {
    await pumpAdmin(tester, usersBackend([]), const UsersScreen());
    await tester.tap(find.byKey(const Key('row-u1')));
    await tester.pumpAndSettle();
    expect(find.text('Android · 1.0.1+2'), findsOneWidget);
    expect(find.text('WRONG PASSWORDS · 30 DAYS'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('Downloaded the PDF plan'), findsOneWidget);
  });

  testWidgets('See all activity calls back with the user', (tester) async {
    (String, String)? got;
    await pumpAdmin(tester, usersBackend([]), UsersScreen(onSeeActivity: (id, name) => got = (id, name)));
    await tester.tap(find.byKey(const Key('row-u1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('See all activity →'));
    await tester.tap(find.text('See all activity →'));
    expect(got, ('u1', 'Aina Rahman'));
  });

  testWidgets("focusUserId opens that user's panel", (tester) async {
    final calls = <String>[];
    await pumpAdmin(tester, usersBackend(calls), const UsersScreen(focusUserId: 'u1'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('GET /api/admin/users/u1')), hasLength(1));
    expect(find.text('aina@example.com'), findsWidgets);
    expect(find.text('WRONG PASSWORDS · 30 DAYS'), findsOneWidget);
  });

  testWidgets('granting Pro confirms then posts', (tester) async {
    final calls = <String>[];
    await pumpAdmin(tester, usersBackend(calls), const UsersScreen());
    await tester.tap(find.byKey(const Key('row-u1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('FR-1'), findsOneWidget);
    await tester.ensureVisible(find.text('Grant 30 days Pro'));
    await tester.tap(find.text('Grant 30 days Pro'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);
    // Granting only adds, so its confirm is the plain clay pill, not the red one.
    expect(tester.widget<PillButton>(find.widgetWithText(PillButton, 'Grant')).style, PillStyle.primary);
    await tester.tap(find.text('Grant'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('POST /api/admin/users/u1/pro')), hasLength(1));
  });

  testWidgets('give 1 design asks for a reason, posts it, and shows the extra', (tester) async {
    final calls = <String>[];
    await pumpAdmin(tester, usersBackend(calls), const UsersScreen());
    await tester.tap(find.byKey(const Key('row-u1')));
    await tester.pumpAndSettle();
    expect(find.text('1 of 3'), findsOneWidget);
    await tester.ensureVisible(find.text('Give 1 design'));
    await tester.tap(find.text('Give 1 design'));
    await tester.pumpAndSettle();
    expect(find.text('Give Aina Rahman 1 more design?'), findsOneWidget);
    await tester.tap(find.text('Bad render result'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Support goodwill').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Give design'));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /api/admin/users/u1/bonus {"reason":"Support goodwill"}'));
    expect(find.text('1 of 4 (incl. 1 extra)'), findsOneWidget);
  });

  testWidgets('suspending a user asks for confirmation then patches', (tester) async {
    final calls = <String>[];
    await pumpAdmin(tester, usersBackend(calls), const UsersScreen());

    await tester.tap(find.byKey(const Key('row-u1')));
    await tester.pumpAndSettle();
    expect(find.text('Suspended'), findsNothing);

    await tester.tap(find.text('Suspend account'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('PATCH')), isEmpty); // waits for the dialog

    expect(tester.widget<PillButton>(find.widgetWithText(PillButton, 'Suspend')).style, PillStyle.destructive);
    await tester.tap(find.text('Suspend'));
    await tester.pumpAndSettle();

    expect(calls, contains('PATCH /api/admin/users/u1 {"status":"suspended"}'));
    expect(find.text('Suspended'), findsWidgets);
  });

  testWidgets('cancelling delete sends nothing', (tester) async {
    final calls = <String>[];
    await pumpAdmin(tester, usersBackend(calls), const UsersScreen());

    await tester.tap(find.byKey(const Key('row-u1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete account'));
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(calls.where((c) => c.startsWith('DELETE')), isEmpty);
    expect(find.byKey(const Key('row-u1')), findsOneWidget);
  });
  testWidgets('Last active sorts on the server; another column drops the server sort', (tester) async {
    final queries = <Map<String, String>>[];
    final client = MockClient((req) async {
      if (req.url.path == '/api/admin/users') queries.add(req.url.queryParameters);
      return jsonResponse({
        'items': [aina()],
        'total': 1,
        'page': 1,
        'limit': 20
      });
    });
    await pumpAdmin(tester, client, const UsersScreen());
    expect(queries.last.containsKey('sort'), isFalse);
    await tester.tap(find.text('LAST ACTIVE'));
    await tester.pumpAndSettle();
    expect(queries.last['sort'], 'lastActive'); // oldest first: quiet users at the top
    await tester.tap(find.text('LAST ACTIVE'));
    await tester.pumpAndSettle();
    expect(queries.last['sort'], '-lastActive');
    await tester.tap(find.text('JOINED'));
    await tester.pumpAndSettle();
    expect(queries.last.containsKey('sort'), isFalse);
  });

  testWidgets('plan filter sends plan=pro', (tester) async {
    final queries = <Map<String, String>>[];
    final client = MockClient((req) async {
      if (req.url.path == '/api/admin/users') queries.add(req.url.queryParameters);
      return jsonResponse({
        'items': [aina()],
        'total': 1,
        'page': 1,
        'limit': 20
      });
    });
    await pumpAdmin(tester, client, const UsersScreen());
    expect(queries.last['plan'] ?? '', '');
    await tester.tap(find.text('All plans'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pro').last);
    await tester.pumpAndSettle();
    expect(queries.last['plan'], 'pro');
  });
}
