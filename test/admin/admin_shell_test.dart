import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/admin_session.dart';
import 'package:forgeroom/admin/widgets/admin_shell.dart';
import 'package:forgeroom/admin_main.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admin_test_utils.dart';
import 'overview_screen_test.dart' show statsFixture;

void main() {
  dotenv.testLoad(); // AppConstants reads API_BASE_URL via dotenv

  void wide(WidgetTester tester) {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('sign-in rejects a non-admin account', (tester) async {
    wide(tester);
    SharedPreferences.setMockInitialValues({});
    final client = MockClient((req) async => http.Response(
          jsonEncode({
            'token': 'tok',
            'user': {'_id': 'u1', 'name': 'Aina', 'email': 'aina@example.com', 'role': 'user'},
          }),
          200,
        ));
    final session = AdminSession(client: client);
    await tester.pumpWidget(AdminApp(session: session, client: client));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('admin-email')), 'aina@example.com');
    await tester.enterText(find.byKey(const Key('admin-password')), 'password1');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text("This account isn't an admin."), findsOneWidget);
    expect(session.signedIn, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('forge_admin_token'), isNull);
    expect(prefs.getString('forge_admin_user'), isNull);
  });

  testWidgets('shell shows the three nav groups and the brand', (tester) async {
    wide(tester);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: AdminSession(),
      child: MaterialApp(
        home: AdminShell(
          section: AdminSection.overview,
          onSelect: (_) {},
          badges: const {AdminSection.feedback: '3'},
          child: const SizedBox(),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    for (final label in [
      'MONITOR',
      'MANAGE',
      'SECURITY',
      'ADMIN CONSOLE',
      'ForgeRoom',
      'Overview',
      'Activity log',
      '3'
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  Future<void> pumpHome(WidgetTester tester, List<Map<String, dynamic>> attention) async {
    final client = MockClient((req) async => jsonResponse({...statsFixture(), 'attention': attention}));
    await pumpAdmin(tester, client, const AdminHome());
  }

  testWidgets('API usage shows no "!" while AI designs are only paused', (tester) async {
    await pumpHome(tester, [
      {'level': 'warning', 'kind': 'system', 'key': 'paused', 'title': 'AI designs are paused', 'body': 'b', 'meta': 'm', 'action': 'Open Settings'},
    ]);
    expect(find.text('!'), findsNothing);
  });

  testWidgets('API usage shows "!" for a critical system item', (tester) async {
    await pumpHome(tester, [
      {'level': 'critical', 'kind': 'system', 'key': 'renders', 'title': 'Room renders failing', 'body': 'b', 'meta': 'm', 'action': 'View API usage'},
    ]);
    expect(find.text('!'), findsOneWidget);
  });

  testWidgets('re-selecting App activity in the menu clears the user filter', (tester) async {
    final feedUrls = <Uri>[];
    final client = MockClient((req) async {
      final path = req.url.path;
      if (path == '/api/admin/users') {
        return jsonResponse({
          'items': [
            {'_id': 'u1', 'name': 'Aina Rahman', 'email': 'aina@example.com', 'role': 'user', 'status': 'active'}
          ],
          'total': 1,
          'page': 1,
          'limit': 20
        });
      }
      if (path == '/api/admin/users/u1') {
        return jsonResponse({
          'user': {'_id': 'u1', 'name': 'Aina Rahman', 'email': 'aina@example.com', 'role': 'user', 'status': 'active'},
          'designs': [],
          'feedback': [],
          'payments': [],
          'recentActivity': [],
          'failedLogins30d': 0,
        });
      }
      if (path == '/api/admin/app-activity/summary') {
        return jsonResponse({'dailyActive': [], 'platforms': {}, 'versions': [], 'features': {}, 'errors': {}, 'security': {}});
      }
      if (path == '/api/admin/app-activity') {
        feedUrls.add(req.url);
        return jsonResponse({'items': [], 'total': 0, 'page': 1, 'limit': 20});
      }
      return jsonResponse({...statsFixture(), 'attention': []});
    });
    await pumpAdmin(tester, client, const AdminHome());
    await tester.tap(find.text('Users').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('row-u1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('See all activity →'));
    await tester.tap(find.text('See all activity →'));
    await tester.pumpAndSettle();
    expect(feedUrls.last.queryParameters['userId'], 'u1');
    expect(find.text('User: Aina Rahman'), findsOneWidget);

    await tester.tap(find.text('App activity').first);
    await tester.pumpAndSettle();
    expect(feedUrls.last.queryParameters.containsKey('userId'), isFalse);
    expect(find.textContaining('User:'), findsNothing);
  });

  testWidgets('the menu lists IKEA cache after API usage', (tester) async {
    wide(tester);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: AdminSession(),
      child: MaterialApp(
        home: AdminShell(section: AdminSection.overview, onSelect: (_) {}, child: const SizedBox()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('IKEA cache')).dy, greaterThan(tester.getTopLeft(find.text('API usage')).dy));
  });

  testWidgets('the menu lists App activity right after Overview', (tester) async {
    wide(tester);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: AdminSession(),
      child: MaterialApp(
        home: AdminShell(section: AdminSection.overview, onSelect: (_) {}, child: const SizedBox()),
      ),
    ));
    await tester.pumpAndSettle();
    final y = tester.getTopLeft(find.text('App activity')).dy;
    expect(y, greaterThan(tester.getTopLeft(find.text('Overview')).dy));
    expect(y, lessThan(tester.getTopLeft(find.text('API usage')).dy));
  });

  testWidgets('the menu lists Styles after Designs', (tester) async {
    wide(tester);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: AdminSession(),
      child: MaterialApp(
        home: AdminShell(section: AdminSection.overview, onSelect: (_) {}, child: const SizedBox()),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Styles')).dy, greaterThan(tester.getTopLeft(find.text('Designs')).dy));
  });
}
