import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/screens/login_screen.dart';
import 'package:forgeroom/screens/register_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/widgets/auth_widgets.dart';
import 'package:forgeroom/widgets/legal_content.dart';
import 'package:provider/provider.dart';

Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ChangeNotifierProvider(
    create: (_) => AuthNotifier(AuthService()),
    child: MaterialApp(home: screen),
  ));
  await tester.pump();
}

void main() {
  dotenv.testLoad();

  // Run 26, farid 04: the password fields and the terms checkbox had no name.
  testWidgets('sign-up fields and the terms checkbox are named for screen readers', (tester) async {
    final sem = tester.ensureSemantics();
    await pumpScreen(tester, const RegisterScreen());
    for (final name in ['Full name', 'Email', 'Password', 'Confirm password']) {
      expect(find.bySemanticsLabel(RegExp('^$name')), findsOneWidget, reason: name);
    }
    expect(tester.getSemantics(find.byType(Checkbox)),
        isSemantics(label: 'I agree to the Terms of Service and Privacy Policy', hasCheckedState: true));
    sem.dispose();
  });

  testWidgets('Google terms note opens the legal viewer on the privacy link', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: GoogleTermsNote()))));

    expect(find.textContaining('By continuing with Google'), findsOneWidget);
    await tester.tapOnText(find.textRange.ofSubstring('Privacy Policy'));
    await tester.pumpAndSettle();

    expect(find.text('Terms & Privacy'), findsOneWidget);
    expect(find.text('What We Collect'), findsOneWidget);
  });

  testWidgets('Google terms note opens the legal viewer on the terms link', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: GoogleTermsNote()))));

    await tester.tapOnText(find.textRange.ofSubstring('Terms of Service'));
    await tester.pumpAndSettle();

    expect(find.text('Lawful Use & Account Security'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Terms & Privacy'), findsNothing);
  });

  // Google sign-in skips the sign-up checkbox, so both screens must carry the note.
  for (final (name, screen) in [('login', const LoginScreen()), ('register', const RegisterScreen())]) {
    testWidgets('$name screen shows the terms note under Continue with Google', (tester) async {
      await pumpScreen(tester, screen);

      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.byType(GoogleTermsNote), findsOneWidget);
      final button = tester.getRect(find.byType(GoogleButton));
      final note = tester.getRect(find.byType(GoogleTermsNote));
      expect(note.top, greaterThan(button.bottom));
    });
  }

  test('privacy policy names every service the backend sends user data to', () {
    final privacy = privacyClauses.map((c) => c.body).join(' ');
    for (final provider in ['Anthropic', 'OpenAI', 'Google', 'Resend', 'Railway', 'MongoDB Atlas']) {
      expect(privacy, contains(provider));
    }
    expect(privacy, contains('support messages'));
  });

  test('legal copy matches the app: Pro is paid, no "I Agree" button wording', () {
    final all = [...termsClauses, ...privacyClauses].map((c) => c.body).join(' ');
    expect(all, contains('ForgeRoom Pro is a paid pass'));
    expect(all, isNot(contains('I Agree')));
    expect(all, isNot(contains('generation quotas')));
  });
}
