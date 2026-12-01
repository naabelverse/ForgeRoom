import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/widgets/auth_widgets.dart';

void main() {
  testWidgets('Google terms note opens the legal viewer on the privacy link', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: GoogleTermsNote()))));

    expect(find.textContaining('By continuing with Google'), findsOneWidget);
    await tester.tapOnText(find.textRange.ofSubstring('Privacy Policy'));
    await tester.pumpAndSettle();

    expect(find.text('Terms & Privacy'), findsOneWidget);
    expect(find.text('What We Collect'), findsOneWidget);
  });
}
