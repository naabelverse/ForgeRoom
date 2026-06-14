import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/screens/splash_screen.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  testWidgets('splash renders the FORGEROOM wordmark without layout errors',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => AuthNotifier(AuthService()),
          child: const SplashScreen(),
        ),
      ),
    );

    // Advance into the hold phase (after type-in, before the ~7.2s route).
    await tester.pump(const Duration(seconds: 5));

    // The bug we are fixing made the wordmark subtree throw at layout time,
    // which would surface here as a non-null exception.
    expect(tester.takeException(), isNull);

    // Each of these letters appears exactly once in "FORGEROOM" — proves the
    // letters are actually built and on screen.
    expect(find.text('F'), findsOneWidget);
    expect(find.text('G'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);

    // Replace the tree so the AnimationController is disposed cleanly
    // (avoids pending-timer / active-ticker test failures).
    await tester.pumpWidget(const SizedBox());
  });
}
