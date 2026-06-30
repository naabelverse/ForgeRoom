import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/screens/explore_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The featured mood card shows the mood's full description in its body; the
  // mood grid card shows only name + subtitle. So matching a description
  // uniquely targets the featured carousel card.
  const moodyBoldDesc =
      'Deep, saturated colour and rich contrast for a room with real presence.';
  const cosyHyggeDesc =
      'Snug Danish warmth — wool, candles, and slow, contented evenings.';

  // Pumps Explore and switches to the Moods tab, in a tall, wide window so the
  // whole feed lays out (the grids shrink-wrap, so off-fold rows would not
  // otherwise be built).
  Future<void> pumpMoods(WidgetTester tester) async {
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

    await tester.tap(find.text('Moods'));
    await tester.pumpAndSettle();
  }

  testWidgets('Featured moods rail is a carousel showing Moody & Bold first '
      'with its badge and CTA', (tester) async {
    await pumpMoods(tester);

    // A swipeable, snapping carousel (PageView).
    expect(find.byType(PageView), findsOneWidget);

    // First card is Moody & Bold: its unique description (carousel-only), the
    // Trending badge, and the "Try this mood" CTA.
    expect(find.text(moodyBoldDesc), findsOneWidget);
    expect(find.text('Trending'), findsWidgets);
    expect(find.text('Try this mood'), findsWidgets);
  });

  testWidgets('Featured moods carousel swipes to the second mood (Cosy & '
      'Hygge)', (tester) async {
    await pumpMoods(tester);

    // Swipe left ~one card (past the snap threshold) and let the page settle.
    final pageView = find.byType(PageView);
    final width = tester.getSize(pageView).width;
    await tester.drag(pageView, Offset(-width * 0.6, 0));
    await tester.pumpAndSettle();

    // Second card in the hardcoded order, matched via its unique description
    // and its Popular badge.
    expect(
      find.descendant(
        of: find.byType(PageView),
        matching: find.text(cosyHyggeDesc),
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
