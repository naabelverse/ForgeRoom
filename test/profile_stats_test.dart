import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/profile_screen.dart';
import 'package:provider/provider.dart';


import 'package:forgeroom/screens/landing_screen.dart';
import 'package:forgeroom/screens/login_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

DesignReport design(String room, String style) =>
    DesignReport.fromJson({'roomType': room, 'style': style});

/// Opens Profile with [history] as the signed-in user's saved designs.
Future<DesignFlowProvider> openProfile(WidgetTester tester, List<DesignReport> history,
    {String? createdAt = '2025-03-14T08:00:00.000Z'}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({
    'forge_auth_token': 'tok',
    'forge_auth_user': jsonEncode({
      '_id': 'u1',
      'name': 'Aina Zahra',
      'email': 'a@b.co',
      if (createdAt != null) 'createdAt': createdAt,
    }),
  });
  final auth = AuthService();
  await auth.loadSession();
  final flow = DesignFlowProvider(auth: auth)..history = history;
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthNotifier(auth)),
      ChangeNotifierProvider.value(value: flow),
      ChangeNotifierProvider(create: (_) => NotificationsProvider()),
    ],
    child: const MaterialApp(home: ProfileScreen()),
  ));
  await tester.pumpAndSettle();
  return flow;
}

/// The number shown above a stat label ("Designs", "Rooms", "Styles").
String stat(WidgetTester tester, String label) {
  final block = find.ancestor(of: find.text(label), matching: find.byType(Column)).first;
  return tester
      .widgetList<Text>(find.descendant(of: block, matching: find.byType(Text)))
      .map((t) => t.data)
      .firstWhere((s) => s != label)!;
}

void main() {
  dotenv.testLoad();

  testWidgets('no designs shows zeros', (tester) async {
    await openProfile(tester, const []);
    expect(stat(tester, 'Designs'), '0');
    expect(stat(tester, 'Rooms'), '0');
    expect(stat(tester, 'Styles'), '0');
  });

  testWidgets('counts designs, distinct rooms and distinct styles, skipping blanks', (tester) async {
    await openProfile(tester, [
      design('Living Room', 'Modern'),
      design('Living Room', 'Modern'),
      design('Bedroom', 'Japandi'),
      design('Kitchen', 'Modern'),
      design('', ''), // an old design with no room or style
    ]);
    expect(stat(tester, 'Designs'), '5');
    expect(stat(tester, 'Rooms'), '3');
    expect(stat(tester, 'Styles'), '2');
  });

  testWidgets('updates when a design is deleted', (tester) async {
    final flow = await openProfile(tester, [design('Bedroom', 'Japandi'), design('Kitchen', 'Modern')]);
    flow.history = [flow.history.first];
    flow.notifyListeners();
    await tester.pumpAndSettle();
    expect(stat(tester, 'Designs'), '1');
    expect(stat(tester, 'Rooms'), '1');
    expect(stat(tester, 'Styles'), '1');
  });

  testWidgets('counts typed rooms once regardless of case', (tester) async {
    await openProfile(tester, [design('Garage', 'Modern'), design('garage ', 'Modern'), design('Bedroom', 'Modern')]);
    expect(stat(tester, 'Rooms'), '2');
  });

  testWidgets('member since is the account creation date', (tester) async {
    await openProfile(tester, const []);
    expect(find.text('Member since March 2025'), findsOneWidget);
  });

  testWidgets('member since is hidden for a session saved before createdAt', (tester) async {
    await openProfile(tester, const [], createdAt: null);
    expect(find.textContaining('Member since'), findsNothing);
  });

  testWidgets('signing out clears the designs so the next account starts empty', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/google_sign_in'),
      (call) async => null,
    );
    final flow = await openProfile(tester, [design('Bedroom', 'Japandi')]);
    await tester.scrollUntilVisible(find.text('Sign out'), 300);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Sign out').last); // confirm in the dialog
    await tester.pumpAndSettle();
    // Lands where a signed-out app start does, not on Log in (AY check note).
    expect(find.byType(LandingScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(flow.history, isEmpty);
  });
}
