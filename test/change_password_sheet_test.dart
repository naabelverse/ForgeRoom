import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/profile_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Signs in a stored session, opens Profile and taps "Change password".
Future<void> tapChangePassword(WidgetTester tester, {bool google = false}) async {
  SharedPreferences.setMockInitialValues({
    'forge_auth_token': 'tok',
    'forge_auth_user': jsonEncode({
      '_id': 'u1',
      'name': 'Aina',
      'email': 'a@b.co',
      if (google) 'googleId': 'g1',
    }),
  });
  final auth = AuthService();
  await auth.loadSession();

  // Wide view: the test font's square glyphs overflow a phone-width stats row.
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthNotifier(auth)),
      ChangeNotifierProvider(create: (_) => DesignFlowProvider(auth: auth)),
      ChangeNotifierProvider(create: (_) => NotificationsProvider()),
    ],
    child: const MaterialApp(home: ProfileScreen()),
  ));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text('Change password'), 200, scrollable: find.byType(Scrollable).first);
  await tester.tap(find.text('Change password'));
  await tester.pumpAndSettle();
}

/// Fills current / new / confirm in the sheet and taps Save.
Future<void> submit(WidgetTester tester, String current, String next, String confirm) async {
  final fields = find.descendant(of: find.byType(BottomSheet), matching: find.byType(TextField));
  await tester.enterText(fields.at(0), current);
  await tester.enterText(fields.at(1), next);
  await tester.enterText(fields.at(2), confirm);
  await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Save')));
  await tester.pumpAndSettle();
}

void main() {
  dotenv.testLoad();

  // AU: the labels were plain text above each field, so a screen reader heard
  // "Enter password" three times, and the eye buttons had no name.
  testWidgets('password fields are named and their eye buttons stay separate buttons', (tester) async {
    final sem = tester.ensureSemantics();
    await tapChangePassword(tester);
    for (final name in ['Current password', 'New password', 'Confirm new password']) {
      expect(find.bySemanticsLabel(RegExp('^$name')), findsOneWidget, reason: name);
    }
    final eyes = find.byTooltip('Show password');
    expect(eyes, findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      expect(tester.getSemantics(eyes.at(i)), isSemantics(isButton: true, isTextField: false, tooltip: 'Show password'));
    }
    sem.dispose();
  });

  testWidgets('Google account gets a note instead of the sheet', (tester) async {
    await tapChangePassword(tester, google: true);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.textContaining('uses Google sign-in'), findsOneWidget);
  });

  testWidgets('invalid input is caught in the app and never reaches the server', (tester) async {
    final sent = <String>[];
    await http.runWithClient(() async {
      await tapChangePassword(tester);

      await submit(tester, '', '', '');
      expect(find.text('Enter your current password'), findsOneWidget);
      expect(find.text('Enter a password'), findsOneWidget);
      expect(find.text('Re-enter your new password'), findsOneWidget);

      await submit(tester, 'Old#Pass1', 'short', 'short');
      expect(find.text('At least 8 characters'), findsOneWidget);

      await submit(tester, 'Old#Pass1', 'New#Pass1', 'New#Pass2');
      expect(find.text('Passwords do not match'), findsOneWidget);

      await submit(tester, 'Old#Pass1', 'Old#Pass1', 'Old#Pass1');
      expect(find.text('Choose a password different from your current one'), findsOneWidget);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/billing/me') return http.Response('{}', 404);
      sent.add(req.url.path);
      return http.Response('{}', 200);
    }));

    expect(sent, isEmpty);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('wrong current password shows the server error on that field', (tester) async {
    await http.runWithClient(() async {
      await tapChangePassword(tester);
      await submit(tester, 'Wrong#Pass1', 'New#Pass1', 'New#Pass1');
    }, () => MockClient((_) async => http.Response('{"error":"Current password is incorrect."}', 401)));

    expect(find.text('Current password is incorrect.'), findsOneWidget);
    expect(find.byType(BottomSheet), findsOneWidget); // still open to retry
  });

  testWidgets('a valid change sends both passwords, closes the sheet and confirms', (tester) async {
    final sent = <String>[];
    await http.runWithClient(() async {
      await tapChangePassword(tester);
      await submit(tester, 'Old#Pass1', 'New#Pass1', 'New#Pass1');
    }, () => MockClient((req) async {
      if (req.url.path == '/api/billing/me') return http.Response('{}', 404);
      sent.add('${req.method} ${req.url.path} ${req.headers['Authorization']} ${req.body}');
      return http.Response('{"ok":true,"token":"tok2"}', 200);
    }));

    expect(sent, [
      'POST /api/auth/change-password Bearer tok {"currentPassword":"Old#Pass1","newPassword":"New#Pass1"}',
    ]);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Password updated'), findsOneWidget);
    // Other devices are signed out, so this one must keep the fresh token.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('forge_auth_token'), 'tok2');
  });
}
