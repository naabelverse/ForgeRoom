import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/home_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/hidden_styles.dart';
import 'package:forgeroom/utils/style_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => HiddenStyles.instance.setHidden(const []));

  Future<void> pumpHome(WidgetTester tester) async {
    dotenv.testLoad();
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 3600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DesignFlowProvider(auth: AuthService())),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()),
        ChangeNotifierProvider(create: (_) => AuthNotifier(AuthService())),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Home Surprise card opens Explore with the wheel up', (tester) async {
    await pumpHome(tester);
    await tester.tap(find.byKey(const Key('home-surprise')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('surprise-spin')), findsOneWidget);
  });

  testWidgets('no Home Surprise card when every Explore style is hidden', (tester) async {
    HiddenStyles.instance.setHidden([for (final l in StyleCatalog.moodSuggestions.values) ...l]);
    await pumpHome(tester);
    expect(find.byKey(const Key('home-surprise')), findsNothing);
  });
}
