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

    // Advance past the type-in + tagline, but before the ~7.2s route so the
    // splash is still mounted. (Don't use pumpAndSettle — the blink/glow/spin
    // controllers repeat forever and would hang it.)
    await tester.pump(const Duration(milliseconds: 5500));

    // The wordmark is a single Text now; the type-in clip must not throw.
    expect(tester.takeException(), isNull);
    expect(find.text('FORGEROOM'), findsOneWidget);
    expect(find.text('AI-ASSISTED INTERIOR DESIGN'), findsOneWidget);

    // Replace the tree so all four AnimationControllers are disposed cleanly
    // (avoids pending-timer / active-ticker test failures).
    await tester.pumpWidget(const SizedBox());
  });
}
