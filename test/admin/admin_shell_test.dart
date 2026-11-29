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
}
