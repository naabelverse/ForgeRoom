import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/utils/measurement_unit.dart';
import 'package:forgeroom/widgets/measurement_unit_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Pumps a screen with one button that opens the sheet, then opens it.
  Future<void> openSheet(
    WidgetTester tester, {
    required ValueChanged<MeasurementUnit> onChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () =>
                  showMeasurementUnitSheet(context, onChanged: onChanged),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('renders all four options with Centimetres selected by default',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await openSheet(tester, onChanged: (_) {});

    expect(find.text('Centimetres'), findsOneWidget);
    expect(find.text('Metres'), findsOneWidget);
    expect(find.text('Feet'), findsOneWidget);
    expect(find.text('Inches'), findsOneWidget);

    // Exactly one card shows the check, and it is the Centimetres card.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final cmCard = find.ancestor(
      of: find.text('Centimetres'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: cmCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });

  testWidgets('selecting Feet persists the choice and reports it via onChanged',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    MeasurementUnit? changed;
    await openSheet(tester, onChanged: (u) => changed = u);

    await tester.tap(find.text('Feet'));
    await tester.pumpAndSettle();

    expect(changed, MeasurementUnit.feet);
    expect(await MeasurementUnitPreference.load(), MeasurementUnit.feet);

    // The check moved onto the Feet card.
    final feetCard = find.ancestor(
      of: find.text('Feet'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: feetCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });

  testWidgets('reopening pre-selects the previously saved unit', (tester) async {
    SharedPreferences.setMockInitialValues(
      {'forge_measurement_unit': 'feet'},
    );
    await openSheet(tester, onChanged: (_) {});

    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final feetCard = find.ancestor(
      of: find.text('Feet'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: feetCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });
}
