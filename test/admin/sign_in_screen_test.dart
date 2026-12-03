import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/sign_in_screen.dart';

void main() {
  testWidgets('eye toggle shows and hides the password', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignInScreen()));
    bool obscured() => tester
        .widget<TextField>(find.descendant(of: find.byKey(const Key('admin-password')), matching: find.byType(TextField)))
        .obscureText;

    expect(obscured(), isTrue);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(obscured(), isFalse);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(obscured(), isTrue);
  });
}
