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

    // Mid chip-strip, before the 1.4s hand-off, so the splash is mounted.
    await tester.pump(const Duration(milliseconds: 700));

    expect(tester.takeException(), isNull);
    expect(find.text('ForgeRoom'), findsOneWidget);
    expect(find.text('AI interior design'), findsOneWidget);

    // Replace the tree so the controller is disposed before it routes.
    await tester.pumpWidget(const SizedBox());
  });
}
