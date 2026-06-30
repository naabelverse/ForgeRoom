import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/screens/explore_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Pumps the Explore screen in a tall window so every card in a category /
  // mood group is laid out. The grids shrink-wrap inside the feed list, so an
  // off-fold row would otherwise not be built and its card not found.
  Future<void> pumpExplore(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExploreScreen(
            onStartDesign: (
                {String? style,
                String? roomType,
                String? description,
                String? mood}) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Opens the advanced-filter sheet, selects the [sortLabel] row, and applies.
  Future<void> applySort(WidgetTester tester, String sortLabel) async {
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sortLabel));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
  }

  // Returns [names] in the order they are laid out within [scope]: row-major,
  // i.e. top-to-bottom then left-to-right across the 2-column grid.
  List<String> layoutOrder(
    WidgetTester tester,
    Finder scope,
    List<String> names,
  ) {
    final placed = names.map((name) {
      final offset = tester.getTopLeft(
        find.descendant(of: scope, matching: find.text(name)),
      );
      return (name: name, dy: offset.dy, dx: offset.dx);
    }).toList()
      ..sort((a, b) {
        const rowTolerance = 8.0; // same-row cards share a top; tolerate jitter.
        if ((a.dy - b.dy).abs() > rowTolerance) return a.dy.compareTo(b.dy);
        return a.dx.compareTo(b.dx);
      });
    return [for (final e in placed) e.name];
  }

  testWidgets('Styles: A–Z orders each category alphabetically', (tester) async {
    await pumpExplore(tester);

    // Narrow to one category so there is exactly one grid and no Featured card.
    // 'Luxe' is a chip label that is not also a style name (avoids collisions).
    await tester.tap(find.text('Luxe'));
    await tester.pumpAndSettle();

    // Glamorous & Luxe is declared as: Modern Glam, Transitional Glam,
    // Art Deco, Hollywood Regency, Maximalist — so alphabetical is a real
    // reorder, not the curated order.
    const luxeAlphabetical = [
      'Art Deco',
      'Hollywood Regency',
      'Maximalist',
      'Modern Glam',
      'Transitional Glam',
    ];

    await applySort(tester, 'A–Z');

    expect(
      layoutOrder(tester, find.byType(GridView), luxeAlphabetical),
      luxeAlphabetical,
    );
  });

  testWidgets('Moods: A–Z orders each group alphabetically', (tester) async {
    await pumpExplore(tester);

    await tester.tap(find.text('Moods'));
    await tester.pumpAndSettle();

    // The first group on the Moods tab is "By feeling / atmosphere"; its
    // declared order starts with "Warm & Cosy", so alphabetical reorders it.
    const atmosphereAlphabetical = [
      'Bright & Cheerful',
      'Cool & Calm',
      'Cosy & Hygge',
      'Dark & Dramatic',
      'Fresh & Clean',
      'Light & Airy',
      'Moody & Bold',
      'Natural & Earthy',
      'Soft & Romantic',
      'Warm & Cosy',
    ];

    await applySort(tester, 'A–Z');

    expect(
      layoutOrder(tester, find.byType(GridView).first, atmosphereAlphabetical),
      atmosphereAlphabetical,
    );
  });
}
