import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/landing_screen.dart';
import 'package:forgeroom/screens/login_screen.dart';
import 'package:forgeroom/screens/profile_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Signs in a stored session, opens Profile and taps "Delete account".
Future<AuthService> openDeleteDialog(WidgetTester tester, {required bool google}) async {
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
  await tester.scrollUntilVisible(find.text('Delete account'), 200, scrollable: find.byType(Scrollable).first);
  await tester.tap(find.text('Delete account'));
  await tester.pumpAndSettle();
  expect(find.text('Delete account?'), findsOneWidget);
  return auth;
}

void main() {
  dotenv.testLoad();

  testWidgets('Cancel closes the dialog without calling the backend', (tester) async {
    final sent = <String>[];
    await http.runWithClient(() async {
      await openDeleteDialog(tester, google: true);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }, () => MockClient((req) async {
      if (req.url.path == '/api/billing/me') return http.Response('{}', 404);
      sent.add(req.method);
      return http.Response('{}', 200);
    }));

    expect(sent, isEmpty);
    expect(find.text('Delete account?'), findsNothing);
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('Google account: Delete sends no password, clears session, goes to login', (tester) async {
    final sent = <String>[];
    final google = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/google_sign_in'),
      (call) async {
        google.add(call.method);
        return null;
      },
    );
    late AuthService auth;
    await http.runWithClient(() async {
      auth = await openDeleteDialog(tester, google: true);
      expect(find.byType(TextField), findsNothing); // no password field for Google
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    }, () => MockClient((req) async {
      if (req.url.path == '/api/billing/me') return http.Response('{}', 404);
      sent.add('${req.method} ${req.url.path} ${req.headers['Authorization']} ${req.body}');
      return http.Response('{"ok":true}', 200);
    }));

    expect(sent, ['DELETE /api/auth/me Bearer tok {}']);
    expect(auth.token, isNull);
    expect(auth.currentUser, isNull);
    expect((await SharedPreferences.getInstance()).getString('forge_auth_token'), isNull);
    expect(find.byType(LandingScreen), findsOneWidget); // same as Sign out
    expect(find.byType(LoginScreen), findsNothing);
    expect(google, contains('signOut')); // next Google sign-in asks which account
  });

  testWidgets('password account: empty password is blocked, wrong one shows the server error', (tester) async {
    final sent = <String>[];
    await http.runWithClient(() async {
      await openDeleteDialog(tester, google: false);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Enter your password to confirm'), findsOneWidget);
      expect(sent, isEmpty);

      await tester.enterText(find.byType(TextField), 'wrong');
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    }, () => MockClient((req) async {
      if (req.url.path == '/api/billing/me') return http.Response('{}', 404);
      sent.add(req.body);
      return http.Response('{"error":"Password is incorrect."}', 401);
    }));

    expect(sent, ['{"password":"wrong"}']);
    expect(find.text('Password is incorrect.'), findsOneWidget);
    expect(find.text('Delete account?'), findsOneWidget); // still open, can retry
  });
}
