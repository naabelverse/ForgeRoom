import 'dart:convert';
import 'dart:typed_data';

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

Future<AuthService> signedIn({required String name, bool google = false}) async {
  SharedPreferences.setMockInitialValues({
    'forge_auth_token': 'tok',
    'forge_auth_user': jsonEncode({
      '_id': 'u1',
      'name': name,
      'email': 'a@b.co',
      if (google) 'googleId': 'g1',
    }),
  });
  final auth = AuthService();
  await auth.loadSession();
  return auth;
}

/// Opens Profile for a stored session and taps the Edit profile button.
Future<void> openEditSheet(WidgetTester tester, AuthService auth) async {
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
  await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Edit profile'));
  await tester.pumpAndSettle();
  expect(find.byType(BottomSheet), findsOneWidget);
}

Finder inSheet(Finder f) => find.descendant(of: find.byType(BottomSheet), matching: f);

Future<void> typeName(WidgetTester tester, String name) async {
  await tester.enterText(inSheet(find.byType(TextField)), name);
  await tester.pump();
}

Future<void> tapSave(WidgetTester tester) async {
  await tester.tap(inSheet(find.text('Save')));
  await tester.pumpAndSettle();
}

/// Records each request and answers PATCH /api/auth/me like the server does.
MockClient backend(List<String> sent) => MockClient((req) async {
      if (req.url.path == '/api/billing/me') return http.Response('{}', 404);
      sent.add('${req.method} ${req.url.path} ${req.body}');
      final name = (jsonDecode(req.body) as Map)['name'];
      return http.Response(
        jsonEncode({
          'user': {'_id': 'u1', 'name': name, 'email': 'a@b.co'},
        }),
        200,
      );
    });

void main() {
  dotenv.testLoad();

  testWidgets('email account: bad names are blocked, a valid one saves and shows everywhere', (tester) async {
    final sent = <String>[];
    final auth = await signedIn(name: 'Aina Rahman');
    await http.runWithClient(() async {
      await openEditSheet(tester, auth);

      await tapSave(tester); // nothing changed yet: Save does nothing
      await typeName(tester, 'Aina');
      expect(find.text('Enter your first and last name'), findsOneWidget);
      await tapSave(tester);
      await typeName(tester, 'Aina ${'a' * 80}');
      expect(find.text('Name must be 80 characters or fewer'), findsOneWidget);
      await tapSave(tester);
      expect(sent, isEmpty);

      await typeName(tester, "  Nur'aina binti Rahman  ");
      await tapSave(tester);
    }, () => backend(sent));

    expect(sent, ['PATCH /api/auth/me {"name":"Nur\'aina binti Rahman"}']); // trimmed
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Profile updated'), findsOneWidget);
    expect(find.text("Nur'aina binti Rahman"), findsWidgets); // profile card refreshed
    expect(auth.currentUser!.name, "Nur'aina binti Rahman");
    final stored = (await SharedPreferences.getInstance()).getString('forge_auth_user')!;
    expect(jsonDecode(stored)['name'], "Nur'aina binti Rahman"); // survives a restart
  });

  testWidgets('Google account: one-word names are fine and the photo stays Google-synced', (tester) async {
    final sent = <String>[];
    final auth = await signedIn(name: 'Aina Rahman', google: true);
    await http.runWithClient(() async {
      await openEditSheet(tester, auth);
      await tester.tap(inSheet(find.text('Change photo')));
      await tester.pump();
      expect(find.text('Photo is synced from your Google account'), findsOneWidget);

      await typeName(tester, 'Aina');
      await tapSave(tester);
      // "Profile updated" queues behind the 2s photo note.
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }, () => backend(sent));

    expect(sent, ['PATCH /api/auth/me {"name":"Aina"}']);
    expect(find.text('Profile updated'), findsOneWidget);
  });

  testWidgets("a server error shows the server's reason and keeps the sheet open", (tester) async {
    final auth = await signedIn(name: 'Aina Rahman');
    await http.runWithClient(() async {
      await openEditSheet(tester, auth);
      await typeName(tester, 'Aina Zahra');
      await tapSave(tester);
    }, () => MockClient((_) async => http.Response('{"error":"Name must be 80 characters or fewer"}', 400)));

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Name must be 80 characters or fewer'), findsOneWidget);
    expect(auth.currentUser!.name, 'Aina Rahman');
  });

  testWidgets('a network failure still gets the generic message', (tester) async {
    final auth = await signedIn(name: 'Aina Rahman');
    await http.runWithClient(() async {
      await openEditSheet(tester, auth);
      await typeName(tester, 'Aina Zahra');
      await tapSave(tester);
    }, () => MockClient((_) async => throw http.ClientException('offline')));

    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
  });

  test('a new photo is uploaded first, then its URL is saved on the profile', () async {
    final sent = <String>[];
    final auth = await signedIn(name: 'Aina Rahman');
    await http.runWithClient(() async {
      await AuthNotifier(auth).updateProfile(
        name: 'Aina Rahman',
        avatarBytes: Uint8List.fromList([1, 2, 3]),
        avatarContentType: 'image/png',
      );
    }, () => MockClient((req) async {
      if (req.url.path == '/api/images') {
        sent.add('POST /api/images ${req.headers['Content-Type']} ${req.bodyBytes}');
        return http.Response('{"url":"https://api.example/api/images/abc"}', 201);
      }
      sent.add('${req.method} ${req.url.path} ${req.body}');
      return http.Response(
        '{"user":{"_id":"u1","name":"Aina Rahman","email":"a@b.co","avatarUrl":"https://api.example/api/images/abc"}}',
        200,
      );
    }));

    expect(sent, [
      'POST /api/images image/png [1, 2, 3]',
      'PATCH /api/auth/me {"name":"Aina Rahman","avatarUrl":"https://api.example/api/images/abc"}',
    ]);
    expect(auth.currentUser!.avatarUrl, 'https://api.example/api/images/abc');
  });
}
