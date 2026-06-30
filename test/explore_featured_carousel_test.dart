import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/screens/explore_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The featured carousel copy is intentionally distinct from the grid entry
  // for the same style, so matching a description uniquely targets the featured
  // card (and not the catalogue grid card of the same name below it).
  const japandiFeaturedDesc =
      'Where Scandinavian warmth meets Japanese restraint — natural wood, soft neutrals, and uncluttered calm.';
  const midCenturyFeaturedDesc =
      'Clean lines, warm woods, and bold retro silhouettes — timeless 1950s confidence, reimagined.';

  // Pumps Explore on its default Styles / 'All' landing view (where the featured
  // carousel renders) in a tall, wide window so the whole feed lays out (the
  // grids shrink-wrap, so off-fold rows would not otherwise be built).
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

  testWidgets('Featured rail is a carousel showing Japandi first with its '
      'badge and CTA', (tester) async {
    await pumpExplore(tester);

    // A swipeable, snapping carousel (PageView) — not the old single card.
    expect(find.byType(PageView), findsOneWidget);

    // First card is Japandi: its unique featured copy, the Trending badge, and
    // the unchanged "Try this style" CTA.
    expect(find.text(japandiFeaturedDesc), findsOneWidget);
    expect(find.text('Trending'), findsWidgets);
    expect(find.text('Try this style'), findsWidgets);
  });

  testWidgets('Featured carousel swipes to the second style (Mid-Century '
      'Modern)', (tester) async {
    await pumpExplore(tester);

    // Swipe left ~one card (past the snap threshold) and let the page settle.
    final pageView = find.byType(PageView);
    final width = tester.getSize(pageView).width;
    await tester.drag(pageView, Offset(-width * 0.6, 0));
    await tester.pumpAndSettle();

    // Second card in the hardcoded order, matched via its unique featured copy
    // (distinct from the grid entry of the same name), and its Popular badge.
    expect(
      find.descendant(
        of: find.byType(PageView),
        matching: find.text(midCenturyFeaturedDesc),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(PageView),
        matching: find.text('Popular'),
      ),
      findsWidgets,
    );
  });
}
