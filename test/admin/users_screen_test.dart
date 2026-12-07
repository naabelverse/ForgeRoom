import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/users_screen.dart';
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
            {'orderNumber': 'FR-1', 'amount': 19, 'status': 'paid', 'source': 'bayarcash', 'createdAt': '2026-11-02T08:00:00.000Z'}
          ],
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
    expect(find.text('Admin'), findsNWidgets(2)); // Plan + Role
    expect(find.byType(Image), findsOneWidget); // only Root has a photo; the rest show initials
    // Every column but Name is centred: each header sits over the middle of its values.
    for (final (header, cell) in [
      ('SIGN-IN', 'Email'),
      ('DESIGNS', '3'),
      ('JOINED', '2 Oct 2026'),
      ('ROLE', 'User'),
      ('PLAN', 'Free'),
      ('STATUS', 'Active'),
    ]) {
      expect(tester.getCenter(find.text(header)).dx, closeTo(tester.getCenter(find.text(cell).first).dx, 0.5),
          reason: header);
    }
    // NAME is centred over its column too, while the names stay left under their avatars.
    expect(tester.getCenter(find.text('NAME')).dx, greaterThan(tester.getTopLeft(find.text('Root')).dx + 50));
    // The centred Designs column keeps a gap before Joined (was "DESIGNSJOINED").
    expect(tester.getTopLeft(find.text('JOINED')).dx - tester.getTopRight(find.text('DESIGNS')).dx,
        greaterThanOrEqualTo(12));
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
  testWidgets('plan filter sends plan=pro', (tester) async {
    final queries = <Map<String, String>>[];
    final client = MockClient((req) async {
      if (req.url.path == '/api/admin/users') queries.add(req.url.queryParameters);
      return jsonResponse({'items': [aina()], 'total': 1, 'page': 1, 'limit': 20});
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
