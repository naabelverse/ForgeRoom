import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/services/hidden_styles.dart';
import 'package:forgeroom/widgets/style_picker_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Pumps a host screen whose button opens the picker and records the result
  // the sheet resolves with (the selected style name, or null when dismissed).
  Future<void> pumpPicker(
    WidgetTester tester, {
    required void Function(String?) onResult,
  }) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  final picked =
                      await showStylePickerSheet(context, selected: null);
                  onResult(picked);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('browse all leaves out hidden styles', (tester) async {
    HiddenStyles.instance.setHidden(['Tropical']);
    addTearDown(() => HiddenStyles.instance.setHidden(const []));
    await pumpPicker(tester, onResult: (_) {});
    expect(find.text('Tropical'), findsNothing);
    expect(find.text('Modern'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'trop');
    await tester.pumpAndSettle();
    expect(find.text('Tropical'), findsNothing);
  });

  testWidgets('row tap → preview; Select returns the name and closes both',
      (tester) async {
    String? result;
    var resolved = false;
    await pumpPicker(tester, onResult: (r) {
      result = r;
      resolved = true;
    });

    expect(find.text('Browse all styles'), findsOneWidget);

    // Tapping a row opens the preview popup rather than selecting immediately.
    await tester.tap(find.text('Minimalist'));
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);

    // Select commits: popup and sheet both close, sheet resolves with the name.
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsNothing);
    expect(find.text('Browse all styles'), findsNothing);
    expect(resolved, isTrue);
    expect(result, 'Minimalist');
  });

  testWidgets('Cancel closes only the popup; sheet stays, nothing selected',
      (tester) async {
    String? result;
    var resolved = false;
    await pumpPicker(tester, onResult: (r) {
      result = r;
      resolved = true;
    });

    await tester.tap(find.text('Minimalist'));
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Popup gone, list still up, sheet not yet resolved.
    expect(find.text('Select'), findsNothing);
    expect(find.text('Browse all styles'), findsOneWidget);
    expect(resolved, isFalse);
    expect(result, isNull);
  });

  testWidgets('a style with no image still previews (synthetic, no crash)',
      (tester) async {
    bool? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                // A name absent from the photo map → styleImageUrl returns null
                // → the popup must fall back to the neutral placeholder, not
                // blank or crash. (Every real StyleCatalog style now has a
                // photo, so this uses a synthetic name.)
                onPressed: () async {
                  confirmed = await showStylePreviewDialog(
                    context,
                    name: '__no_such_style__',
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);
  });
}
