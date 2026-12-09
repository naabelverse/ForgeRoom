import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/widgets/legal_content.dart';

void main() {
  test('Privacy discloses app activity logging', () {
    final c = privacyClauses.firstWhere((c) => c.lead == 'What We Collect');
    expect(c.body, contains('We keep it for 90 days to support and improve the app.'));
  });

  testWidgets('legal content states the Pro refund policy and names Bayarcash', (tester) async {
    tester.view.physicalSize = const Size(1080, 20000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: LegalContent())),
    ));

    expect(find.text('ForgeRoom Pro'), findsOneWidget);
    expect(find.textContaining('a pass cannot be refunded once you have made a design with it', findRichText: true), findsOneWidget);
    expect(find.textContaining('Profile › Request a refund', findRichText: true), findsOneWidget);
    expect(find.textContaining('within 14 working days', findRichText: true), findsOneWidget);
    expect(find.textContaining('Bayarcash', findRichText: true), findsOneWidget);
    // Carry-over only from a pass still active at purchase (createPass in backend/utils/plan.js).
    expect(find.textContaining('If you buy again before your pass ends', findRichText: true), findsOneWidget);
  });

  testWidgets('privacy says the room photo is stored with a saved design', (tester) async {
    tester.view.physicalSize = const Size(1080, 20000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: LegalContent())),
    ));
    expect(
        find.textContaining(
            'If you save a design, your original room photo is stored with it so you can compare before and after. Only you can see it, and it is deleted when you delete the design or your account.',
            findRichText: true),
        findsOneWidget);
    expect(find.textContaining('is not stored', findRichText: true), findsNothing);
  });
}
