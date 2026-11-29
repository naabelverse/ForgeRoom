import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/screens/explore_screen.dart';
import 'package:forgeroom/utils/style_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const vibes = [
    'Warm & Cosy', 'Calm & Airy', 'Natural & Earthy',
    'Moody & Bold', 'Bright & Playful', 'Luxe & Polished',
  ];

  // Tall window so the whole shrink-wrapped grid lays out.
  Future<void> pumpExplore(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ExploreScreen(
          onStartDesign: ({String? style, String? roomType, String? description, String? mood}) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('each vibe narrows the grid to its mapped styles and toggles off',
      (tester) async {
    await pumpExplore(tester);
    expect(find.text('All styles'), findsOneWidget);
    for (final v in vibes) {
      expect(find.text(v), findsOneWidget);
    }

    for (final v in vibes) {
      await tester.tap(find.text(v));
      await tester.pumpAndSettle();
      // A mapped name Explore lacks would throw in build and fail here.
      expect(tester.takeException(), isNull, reason: v);
      expect(find.text('Styles for $v'), findsOneWidget);
      final mapped = StyleCatalog.moodSuggestions[v]!;
      for (final s in mapped) {
        expect(find.text(s), findsOneWidget, reason: '$v → $s');
      }

      await tester.tap(find.text(v)); // tap again clears
      await tester.pumpAndSettle();
      expect(find.text('All styles'), findsOneWidget);
    }
  });

  test('every style belongs to exactly one vibe, and only the six vibes exist', () {
    expect(StyleCatalog.moodSuggestions.keys.toSet(), vibes.toSet());
    final all = StyleCatalog.moodSuggestions.values.expand((s) => s).toList();
    expect(all.toSet().length, all.length, reason: 'a style is in two vibes');
    for (final s in all) {
      expect(StyleCatalog.all, contains(s), reason: s);
    }
  });

  testWidgets('All styles shows exactly the mapped styles, nothing else',
      (tester) async {
    await pumpExplore(tester);
    final mapped = StyleCatalog.moodSuggestions.values.expand((s) => s).toList();
    for (final s in mapped) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.textContaining('room ideas'), findsNWidgets(mapped.length));
  });

  testWidgets('search spans all styles and reports misses', (tester) async {
    await pumpExplore(tester);
    await tester.tap(find.text('Bright & Playful'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'deco');
    await tester.pumpAndSettle();
    expect(find.text("1 result for 'deco'"), findsOneWidget);
    expect(find.text('Art Deco'), findsOneWidget);
    // The vibe grid hides while searching (search ignores the vibe)...
    expect(find.text('Bright & Playful'), findsNothing);

    // ...and the picked vibe comes back once the search is cleared.
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Styles for Bright & Playful'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No results found'), findsOneWidget);
  });
}
