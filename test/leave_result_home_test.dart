// Run 12 (aminah 42; farid 24, 26, 40): closing a fresh result left a
// half-filled form over Home. The user chose: go Home, form cleared.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/home_screen.dart';
import 'package:forgeroom/services/auth_service.dart';

class _InstantFlow extends DesignFlowProvider {
  _InstantFlow() : super(auth: AuthService());
  @override
  Future<void> runDesignPipeline() async {
    report = const DesignReport(
      title: 'Fresh room', roomType: 'Bedroom', style: 'Modern', description: '',
      dimensions: RoomDimensions(lengthM: 4, widthM: 3, heightM: 2.5),
      vlmAnalysis: '', layoutRecommendations: [], colorPalette: [],
      decorationIdeas: [], furniture: []);
    stage = DesignFlowStage.done;
    notifyListeners();
  }
}

void main() {
  testWidgets('closing a fresh result goes Home and the form starts empty', (tester) async {
    dotenv.testLoad();
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final flow = _InstantFlow();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<DesignFlowProvider>.value(value: flow),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => AuthNotifier(AuthService())),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Start new design'));
    await tester.pumpAndSettle();
    flow
      ..setPhoto(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII='))
      ..setRoomType('Bedroom')
      ..setStyle('Modern');
    const note = 'Keep the wardrobe';
    await tester.enterText(find.byType(TextField).first, note);
    final fields = find.byType(TextField);
    for (var i = 1; i <= 3; i++) {
      await tester.enterText(fields.at(fields.evaluate().length - i), '3');
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generate design'));
    await tester.pumpAndSettle();
    expect(find.text('Fresh room'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Start new design'), findsOneWidget, reason: 'nav is back: Home, not the form');
    expect(find.text('Generate design'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Start new design'));
    await tester.pumpAndSettle();
    expect(find.text(note), findsNothing, reason: 'old description kept');
    expect(find.text('3'), findsNothing, reason: 'old size kept');
  });

  // Run 29 aminah 24 (AM): the pill rode up with the number keyboard and hid
  // Budget. Mockup A: it steps aside while the keyboard is up.
  testWidgets('the form pill hides while the keyboard is up', (tester) async {
    dotenv.testLoad();
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<DesignFlowProvider>.value(value: _InstantFlow()),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => AuthNotifier(AuthService())),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Start new design'));
    await tester.pumpAndSettle();
    final pill = find.bySemanticsLabel('Close design');
    expect(pill, findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 780); // 260 dp keyboard
    await tester.pumpAndSettle();
    expect(pill, findsNothing, reason: 'pill still over the form with the keyboard up');

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(pill, findsOneWidget, reason: 'pill back once the keyboard is down');
  });
}
