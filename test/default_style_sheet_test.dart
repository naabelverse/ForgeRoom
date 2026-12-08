import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/services/hidden_styles.dart';
import 'package:forgeroom/utils/default_style.dart';
import 'package:forgeroom/widgets/default_style_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Pumps a screen with one button that opens the sheet, then opens it.
  Future<void> openSheet(
    WidgetTester tester, {
    required ValueChanged<String> onChanged,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () =>
                  showDefaultStyleSheet(context, onChanged: onChanged),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('default style sheet leaves out hidden options', (tester) async {
    SharedPreferences.setMockInitialValues({});
    HiddenStyles.instance.setHidden(['Tropical']);
    addTearDown(() => HiddenStyles.instance.setHidden(const []));
    await openSheet(tester, onChanged: (_) {});
    expect(find.text('Tropical'), findsNothing);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Japandi'), findsOneWidget);
    for (final o in DefaultStylePreference.options.where((o) => o != 'Tropical')) {
      expect(find.text(o), findsOneWidget);
    }
  });

  testWidgets('renders Auto and all six styles, with Auto selected by default',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await openSheet(tester, onChanged: (_) {});

    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Minimalist'), findsOneWidget);
    expect(find.text('Scandinavian'), findsOneWidget);
    expect(find.text('Industrial'), findsOneWidget);
    expect(find.text('Tropical'), findsOneWidget);
    expect(find.text('Modern'), findsOneWidget);
    expect(find.text('Japandi'), findsOneWidget);

    // Exactly one card shows the check, and it is the Auto card.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final autoCard = find.ancestor(
      of: find.text('Auto'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(of: autoCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });

  testWidgets(
      'selecting a style persists the choice and reports it via onChanged',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    String? changed;
    await openSheet(tester, onChanged: (v) => changed = v);

    // Japandi is the last card and may sit below the fold on small viewports;
    // bring it into view before tapping.
    await tester.ensureVisible(find.text('Japandi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Japandi'));
    await tester.pumpAndSettle();

    expect(changed, 'Japandi');
    expect(await DefaultStylePreference.load(), 'Japandi');

    // The check moved onto the Japandi card.
    final japandiCard = find.ancestor(
      of: find.text('Japandi'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(
          of: japandiCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });

  testWidgets('reopening pre-selects the previously saved style',
      (tester) async {
    SharedPreferences.setMockInitialValues({'forge_default_style': 'Modern'});
    await openSheet(tester, onChanged: (_) {});

    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    final modernCard = find.ancestor(
      of: find.text('Modern'),
      matching: find.byType(InkWell),
    );
    expect(
      find.descendant(
          of: modernCard, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
  });
}
