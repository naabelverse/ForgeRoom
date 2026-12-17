import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/home_screen.dart';
import 'package:forgeroom/screens/input_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/hidden_styles.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => HiddenStyles.instance.setHidden(const []));

  Future<DesignFlowProvider> pumpInput(WidgetTester tester, {String? mood, String? savedDefault}) async {
    SharedPreferences.setMockInitialValues({if (savedDefault != null) 'forge_default_style': savedDefault});
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final flow = DesignFlowProvider(auth: AuthService());
    if (mood != null) flow.setMood(mood);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();
    return flow;
  }

  testWidgets('input featured row leaves out hidden styles', (tester) async {
    HiddenStyles.instance.setHidden(['Industrial']);
    await pumpInput(tester);
    for (final s in ['Modern', 'Scandinavian', 'Minimalist', 'Japandi']) {
      expect(find.text(s), findsOneWidget);
    }
    expect(find.text('Industrial'), findsNothing);
  });

  testWidgets('input mood with every style hidden shows the shown Popular ones', (tester) async {
    HiddenStyles.instance.setHidden(['Farmhouse', 'Rustic', 'Cottagecore', 'Industrial']);
    await pumpInput(tester, mood: 'Warm & Cosy');
    expect(find.text('Farmhouse'), findsNothing);
    expect(find.text('Modern'), findsOneWidget);
    expect(find.text('Japandi'), findsOneWidget);
    expect(find.text('Industrial'), findsNothing);
  });

  testWidgets('input chip rebuilds when a style is hidden later', (tester) async {
    await pumpInput(tester);
    expect(find.text('Industrial'), findsOneWidget);
    HiddenStyles.instance.setHidden(['Industrial']);
    await tester.pumpAndSettle();
    expect(find.text('Industrial'), findsNothing);
  });

  testWidgets('a seeded default that is hidden later is dropped', (tester) async {
    final flow = await pumpInput(tester, savedDefault: 'Japandi');
    expect(flow.style, 'Japandi');
    HiddenStyles.instance.setHidden(['Japandi']);
    await tester.pumpAndSettle();
    expect(flow.style, '');
  });

  testWidgets('a style the user tapped stays when hidden later', (tester) async {
    final flow = await pumpInput(tester);
    await tester.tap(find.text('Industrial'));
    await tester.pumpAndSettle();
    expect(flow.style, 'Industrial');
    HiddenStyles.instance.setHidden(['Industrial']);
    await tester.pumpAndSettle();
    expect(flow.style, 'Industrial');
  });

  testWidgets('home chips leave out hidden styles', (tester) async {
    dotenv.testLoad();
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(2400, 3600); // tall enough to build the style chips under the Surprise card
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    HiddenStyles.instance.setHidden(['Japandi']);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DesignFlowProvider(auth: AuthService())),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => AuthNotifier(AuthService())),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();
    for (final l in ['Boho', 'Scandinavian', 'Modern']) {
      expect(find.text(l), findsOneWidget);
    }
    expect(find.text('Japandi'), findsNothing);
  });
}
