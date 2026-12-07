import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/input_screen.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('budget chips set budgetRm; Other takes a typed amount', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final flow = DesignFlowProvider(auth: AuthService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();

    Future<void> tap(String label) async {
      // The room type section also has an "Other" chip; budget's comes last.
      final chip = find.text(label).last;
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }

    Future<void> typeOther(String chip, String amount) async {
      await tap(chip);
      await tester.enterText(find.byType(TextField).last, amount);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    }

    expect(flow.budgetRm, isNull);
    await tap('RM 2,000');
    expect(flow.budgetRm, 2000);
    await tap('Other');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(flow.budgetRm, 2000);
    await typeOther('Other', '3,500');
    expect(flow.budgetRm, 3500);
    expect(find.text('RM 3,500'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget); // room's only
    await typeOther('RM 3,500', '50');
    expect(flow.budgetRm, 3500);
    await typeOther('RM 3,500', '1000');
    expect(flow.budgetRm, 1000);
    expect(find.text('Other'), findsNWidgets(2));
    expect(flow.hasUnsavedInput, isTrue);
    await tap('No limit');
    expect(flow.budgetRm, isNull);
    expect(flow.hasUnsavedInput, isFalse);
  });

  // Tester finding: the empty photo card looked tappable but did nothing.
  testWidgets('tapping the empty photo card opens the gallery', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/image_picker'), (c) async {
      calls.add(c);
      return null;
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: DesignFlowProvider(auth: AuthService()),
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a photo of the room'));
    await tester.pumpAndSettle();
    expect(calls.single.arguments['source'], 1); // ImageSource.gallery
  });

  // Tester finding (run 8, farid) and live check: screen readers heard the
  // size fields with no name.
  testWidgets('size fields are named for screen readers', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(1000, 3200); // the list builds lazily
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: DesignFlowProvider(auth: AuthService()),
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();
    for (final name in ['Length', 'Width', 'Height']) {
      await tester.ensureVisible(find.text(name));
      await tester.pumpAndSettle();
      final field = find.descendant(
          of: find.ancestor(of: find.text(name), matching: find.byType(Column)).first,
          matching: find.byType(TextField));
      expect(tester.getSemantics(field),
          isSemantics(label: name, isTextField: true));
    }
    // Run 25: the description box was named only by its example text.
    final about = find.byWidgetPredicate((w) => w is TextField && w.maxLines == 4);
    await tester.ensureVisible(about);
    await tester.pumpAndSettle();
    final label = tester.getSemantics(about).label;
    expect(label, startsWith('About the room'));
    // AQ: Malay in is fine, the design comes back in English; say so up front.
    expect(find.textContaining('You can write in Malay; your design comes back in English.'), findsOneWidget);
    handle.dispose();
  });
}
