import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/screens/splash_screen.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  testWidgets('splash renders the ForgeRoom wordmark without layout errors',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => AuthNotifier(AuthService()),
          child: const SplashScreen(),
        ),
      ),
    );

    // Mid-drawing (pen tip on the line), then line done and wordmark in,
    // before the 2.6s hand-off.
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 1400));

    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('splash-wordmark')), findsOneWidget);
    expect(find.text('AI-assisted interior design'), findsOneWidget);

    // Replace the tree so the controller is disposed before it routes.
    await tester.pumpWidget(const SizedBox());
  });
}
