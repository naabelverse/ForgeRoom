import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/screens/login_screen.dart';
import 'package:forgeroom/screens/register_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/widgets/auth_widgets.dart';
import 'package:forgeroom/widgets/forge_button.dart';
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
    // The field's MergeSemantics must not swallow its eye button.
    final eyes = find.byTooltip('Show password');
    expect(eyes, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      expect(tester.getSemantics(eyes.at(i)), isSemantics(isButton: true, isTextField: false, tooltip: 'Show password'));
    }
    // AY: the eye sits on the field's suffix slot, and a tap there reaches it.
    final slot = find.byWidgetPredicate((w) => w is CompositedTransformTarget && w.child is SizedBox).first;
    expect(tester.getCenter(eyes.first), tester.getCenter(slot));
    await tester.tapAt(tester.getCenter(slot));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);
    sem.dispose();
  });

  // AV (run 4 anna, run 13 aminah): a sign-up error stayed on screen after the
  // user had fixed what it was about.
  testWidgets('a sign-up error clears once the form changes', (tester) async {
    await pumpScreen(tester, const RegisterScreen());
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Aina Rahman');
    await tester.enterText(fields.at(1), 'aina@example.com');
    await tester.enterText(fields.at(2), 'Tester#2026a');
    await tester.enterText(fields.at(3), 'Tester#2026a');
    await tester.tap(find.text('Create account'));
    await tester.pump();
    expect(find.textContaining('Please agree to the Terms'), findsOneWidget);

    await tester.enterText(fields.at(1), 'aina2@example.com');
    await tester.pump();
    expect(find.textContaining('Please agree to the Terms'), findsNothing);
  });

  // Recurring tester note: the scroll to the end of the terms is long.
  testWidgets('Skip to end unlocks I agree in the sign-up terms dialog', (tester) async {
    await pumpScreen(tester, const RegisterScreen());
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    ForgeButton agree() => tester.widget<ForgeButton>(find.widgetWithText(ForgeButton, 'I agree'));
    expect(agree().onPressed, isNull);

    await tester.tap(find.text('Skip to end'));
    await tester.pumpAndSettle();
    expect(find.text('Skip to end'), findsNothing);
    expect(agree().onPressed, isNotNull);
    await tester.tap(find.text('I agree'));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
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
