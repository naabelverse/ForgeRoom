import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:forgeroom/services/event_log.dart';
import 'package:forgeroom/screens/explore_screen.dart';
import 'package:forgeroom/services/hidden_styles.dart';
import 'package:forgeroom/widgets/surprise_wheel_sheet.dart';
import 'package:forgeroom/utils/style_catalog.dart';
import 'package:forgeroom/utils/style_guides.dart';
import 'package:forgeroom/utils/style_images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const vibes = [
    'Warm & Cosy',
    'Calm & Airy',
    'Natural & Earthy',
    'Moody & Bold',
    'Bright & Playful',
    'Luxe & Polished',
  ];

  tearDown(() => HiddenStyles.instance.setHidden(const []));

  // Tall window so the whole shrink-wrapped grid lays out.
  Future<void> pumpExplore(WidgetTester tester, {Random? random}) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      key: UniqueKey(),
      home: Scaffold(
        body: ExploreScreen(
          random: random,
          onStartDesign: ({String? style, String? roomType, String? description, String? mood}) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('each vibe narrows the grid to its mapped styles and toggles off', (tester) async {
    await pumpExplore(tester);
    expect(find.text('All styles'), findsOneWidget);

    for (final v in vibes) {
      await tester.tap(find.text(v).first); // the tile sits above the grid
      await tester.pumpAndSettle();
      // A mapped name Explore lacks would throw in build and fail here.
      expect(tester.takeException(), isNull, reason: v);
      expect(find.text('Styles for $v'), findsOneWidget);
      final mapped = StyleCatalog.moodSuggestions[v]!;
      for (final s in mapped) {
        expect(find.text(s), findsOneWidget, reason: '$v → $s');
      }

      await tester.tap(find.text(v).first); // tap again clears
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

  test(
      'Browse all styles tallies with Explore: its styles plus Modern, each '
      'with a photo', () {
    final explore = StyleCatalog.moodSuggestions.values.expand((s) => s).toSet();
    expect(StyleCatalog.all.toSet(), {...explore, 'Modern'});
    expect(StyleCatalog.all.toSet().length, StyleCatalog.all.length, reason: 'a style is listed twice');
    for (final s in StyleCatalog.all) {
      expect(styleImageUrl(s), isNotNull, reason: s);
    }
    // The five chips follow the same order as the full list.
    expect(StyleCatalog.popular, StyleCatalog.all.where(StyleCatalog.popular.contains).toList());
  });

  test('every Explore style has a full guide for its detail page', () {
    final explore = StyleCatalog.moodSuggestions.values.expand((s) => s).toSet();
    expect(styleGuides.keys.toSet(), explore);
    for (final MapEntry(key: s, value: g) in styleGuides.entries) {
      expect(g.palette.length, 5, reason: s);
      expect(g.materials.length, greaterThanOrEqualTo(3), reason: s);
      expect(g.pieces.length, greaterThanOrEqualTo(3), reason: s);
      expect(g.tip, isNotEmpty, reason: s);
    }
  });

  testWidgets(
      'All styles shows exactly the mapped styles, each labelled with '
      'its vibe', (tester) async {
    await pumpExplore(tester);
    final mapped = StyleCatalog.moodSuggestions.values.expand((s) => s).toList();
    for (final s in mapped) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    // Each vibe name shows once on its tile plus once per card labelled with
    // it, so the totals prove every card carries its own vibe and no card is
    // extra (an unmapped style would also throw in its `vibe` getter).
    for (final v in vibes) {
      final n = StyleCatalog.moodSuggestions[v]!.length;
      expect(find.text(v), findsNWidgets(1 + n), reason: v);
    }
  });

  testWidgets(
      'detail page shows the vibe\'s other styles; tapping one swaps '
      'the page so Back still returns to Explore', (tester) async {
    await pumpExplore(tester);
    await tester.tap(find.text('Minimalist'));
    await tester.pumpAndSettle();
    expect(find.text('More in Calm & Airy'), findsOneWidget);
    expect(find.text('Start a design'), findsOneWidget);
    expect(find.text('Colour palette'), findsOneWidget);
    expect(find.text('Matte plaster'), findsOneWidget); // a Minimalist material
    expect(find.textContaining(styleGuides['Minimalist']!.tip, findRichText: true), findsOneWidget);
    for (final s in ['Scandinavian', 'Japandi', 'Coastal / Hamptons']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }

    await tester.tap(find.text('Scandinavian'));
    await tester.pumpAndSettle();
    expect(find.text('Minimalist'), findsOneWidget); // now in the rail
    expect(find.text('More in Calm & Airy'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('All styles'), findsOneWidget);
  });

  testWidgets('search spans all styles and reports misses', (tester) async {
    await pumpExplore(tester);
    await tester.tap(find.text('Bright & Playful').first);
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
    expect(find.byKey(const Key('modern-note')), findsNothing);
  });

  testWidgets('searching "mod" or "modern" explains where plain Modern is', (tester) async {
    await pumpExplore(tester);
    expect(find.byKey(const Key('modern-note')), findsNothing);
    for (final q in ['mod', 'Modern']) {
      await tester.enterText(find.byType(TextField), q);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('modern-note')), findsOneWidget, reason: q);
    }
    await tester.enterText(find.byType(TextField), 'organic modern');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('modern-note')), findsNothing);
  });

  const warm = ['Farmhouse', 'Rustic', 'Cottagecore'];

  testWidgets('hidden style is gone from all styles, search and its vibe', (tester) async {
    HiddenStyles.instance.setHidden(const ['Tropical']);
    await pumpExplore(tester);
    expect(find.text('Tropical'), findsNothing);
    expect(find.text('Wabi-Sabi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'trop');
    await tester.pumpAndSettle();
    expect(find.text("0 results for 'trop'"), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Natural & Earthy').first);
    await tester.pumpAndSettle();
    expect(find.text('Styles for Natural & Earthy'), findsOneWidget);
    for (final s in ['Organic Modern', 'Wabi-Sabi', 'Mediterranean']) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    expect(find.text('Tropical'), findsNothing);

    await tester.tap(find.text('Wabi-Sabi'));
    await tester.pumpAndSettle();
    expect(find.text('More in Natural & Earthy'), findsOneWidget);
    expect(find.text('Tropical'), findsNothing);
    expect(find.text('Mediterranean'), findsOneWidget);
  });

  testWidgets('a vibe with every style hidden loses its chip', (tester) async {
    HiddenStyles.instance.setHidden(warm);
    await pumpExplore(tester);
    expect(find.text('Warm & Cosy'), findsNothing);
    expect(find.text('Calm & Airy'), findsWidgets);
  });

  testWidgets('the picked vibe falls back to All styles when emptied', (tester) async {
    await pumpExplore(tester);
    await tester.tap(find.text('Warm & Cosy').first);
    await tester.pumpAndSettle();
    expect(find.text('Styles for Warm & Cosy'), findsOneWidget);

    HiddenStyles.instance.setHidden(warm);
    await tester.pumpAndSettle();
    expect(find.text('All styles'), findsOneWidget);
    expect(find.text('Styles for Warm & Cosy'), findsNothing);
    expect(find.text('Clear'), findsNothing);
  });

  testWidgets('the wheel gets only shown styles and vibes', (tester) async {
    HiddenStyles.instance.setHidden(warm);
    // Several seeds: with Warm & Cosy still on the wheel one would land on it.
    for (final seed in List.generate(15, (i) => i + 1)) {
      await pumpExplore(tester, random: Random(seed));
      await tester.tap(find.byKey(const Key('surprise-me')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('surprise-spin')));
      await tester.pumpAndSettle();
      await tester.pump(kSurprisePause + const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('You landed on Warm & Cosy'), findsNothing, reason: 'seed $seed');
      expect(find.textContaining('You landed on '), findsOneWidget, reason: 'seed $seed');
    }
  });

  testWidgets('no Surprise pill when every Explore style is hidden', (tester) async {
    HiddenStyles.instance.setHidden([for (final l in StyleCatalog.moodSuggestions.values) ...l]);
    await pumpExplore(tester);
    expect(find.byKey(const Key('surprise-me')), findsNothing);
  });

  testWidgets('opening a style records explore_style_open with its name', (tester) async {
    EventLog.reset();
    await pumpExplore(tester);
    final style = StyleCatalog.moodSuggestions.values.first.first;
    await tester.tap(find.text(style).first);
    await tester.pumpAndSettle();
    expect(EventLog.pending.last, {'type': 'explore_style_open', 'label': style});
  });
}
