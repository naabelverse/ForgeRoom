import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/screens/explore_screen.dart';
import 'package:forgeroom/utils/style_catalog.dart';
import 'package:forgeroom/widgets/surprise_wheel_sheet.dart';

void main() {
  test('wheelTarget lands on the requested slice', () {
    for (final current in [0.0, 37.5, 2000.0]) {
      for (var slice = 0; slice < 6; slice++) {
        for (final jitter in [-20.0, 0.0, 20.0]) {
          final to = wheelTarget(current: current, slice: slice, jitter: jitter);
          expect(sliceAtPointer(to), slice);
          expect(to, greaterThanOrEqualTo(current + 1440));
        }
      }
    }
  });

  test('wheelTarget and sliceAtPointer agree for 5 slices', () {
    for (final current in [0.0, 37.5, 2000.0]) {
      for (var slice = 0; slice < 5; slice++) {
        for (final jitter in [-20.0, 0.0, 20.0]) {
          final to = wheelTarget(current: current, slice: slice, jitter: jitter, slices: 5);
          expect(sliceAtPointer(to, slices: 5), slice);
        }
      }
    }
  });

  test('pickSurprise never repeats the last pick', () {
    final r = Random(1);
    const pool = ['Industrial', 'Dark Academia', 'Art Deco'];
    for (var n = 0; n < 50; n++) {
      expect(pickSurprise(pool, last: 'Art Deco', random: r), isNot('Art Deco'));
    }
    expect(pickSurprise(['Rustic'], last: 'Rustic', random: r), 'Rustic');
  });

  group('Surprise sheet', () {
    final started = <Map<String, String?>>[];
    var spins = 0; // one nextDouble() per spin (the jitter)
    setUp(() {
      started.clear();
      spins = 0;
    });

    Future<void> pumpExplore(WidgetTester t,
        {bool reduced = false, Size? size, int seed = 7}) async {
      t.view.physicalSize = size ?? const Size(1000, 3200);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final home = Scaffold(
        body: ExploreScreen(
          random: _CountingRandom(Random(seed), () => spins++),
          onStartDesign: ({String? style, String? roomType, String? description, String? mood}) =>
              started.add({'style': style, 'description': description, 'mood': mood}),
        ),
      );
      await t.pumpWidget(MaterialApp(
        key: UniqueKey(),
        builder: reduced
            ? (c, child) => MediaQuery(
                  data: MediaQuery.of(c).copyWith(disableAnimations: true),
                  child: child!,
                )
            : null,
        home: home,
      ));
      await t.pumpAndSettle();
    }

    // pumpAndSettle stops during the post-spin pause (no frame scheduled).
    Future<void> settle(WidgetTester t) async {
      await t.pumpAndSettle();
      await t.pump(kSurprisePause + const Duration(milliseconds: 100));
      await t.pumpAndSettle();
    }

    String landedVibe(WidgetTester t) => StyleCatalog.moodSuggestions.keys
        .firstWhere((v) => find.text('You landed on $v').evaluate().isNotEmpty);

    String resultStyle(WidgetTester t) {
      final result = find.byKey(const Key('surprise-result'));
      return StyleCatalog.all.firstWhere((s) =>
          find.descendant(of: result, matching: find.text(s)).evaluate().isNotEmpty);
    }

    testWidgets('spin lands on a vibe and reveals one of its styles', (t) async {
      await pumpExplore(t);
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      expect(find.text('Spin the wheel'), findsOneWidget);
      expect(find.text('Spin for a vibe'), findsOneWidget);
      expect(find.text('Land on a feeling, then we deal you a style from it.'), findsOneWidget);
      await t.tap(find.byKey(const Key('surprise-spin')));
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Spinning…'), findsOneWidget);
      await t.tap(find.byKey(const Key('surprise-spin')), warnIfMissed: false); // double tap
      await settle(t);
      expect(spins, 1);
      final vibe = landedVibe(t);
      expect(StyleCatalog.moodSuggestions[vibe], contains(resultStyle(t)));
    });

    testWidgets('the flip shows the picked style, not the first of the vibe', (t) async {
      // Several seeds so the pick is not (only) the vibe's first style.
      var differed = false;
      for (final seed in [1, 2, 3, 4, 5]) {
        await pumpExplore(t, seed: seed);
        await t.tap(find.byKey(const Key('surprise-me')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('surprise-spin')));
        // Step through the flip until the front shows (past the half turn).
        final front = find.byKey(const Key('surprise-result'));
        for (var i = 0; i < 400 && front.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
        expect(front, findsOneWidget); // flip not finished
        expect(find.text('Start design with this'), findsNothing);
        final mid = resultStyle(t);
        await settle(t);
        expect(resultStyle(t), mid, reason: 'seed $seed');
        if (mid != StyleCatalog.moodSuggestions[landedVibe(t)]!.first) differed = true;
      }
      expect(differed, isTrue);
    });

    testWidgets('a selected vibe skips the wheel', (t) async {
      await pumpExplore(t);
      await t.tap(find.text('Moody & Bold').first);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      expect(find.text('Spin the wheel'), findsNothing);
      expect(find.text('Shuffling Moody & Bold'), findsOneWidget);
      expect(StyleCatalog.moodSuggestions['Moody & Bold'], contains(resultStyle(t)));
    });

    testWidgets('search active ignores the selected vibe', (t) async {
      await pumpExplore(t);
      await t.tap(find.text('Moody & Bold').first);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'a');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      expect(find.text('Spin the wheel'), findsOneWidget);
    });

    testWidgets('Start design seeds style, mood and description', (t) async {
      await pumpExplore(t);
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-spin')));
      await settle(t);
      final vibe = landedVibe(t);
      final style = resultStyle(t);
      await t.tap(find.text('Start design with this'));
      await t.pumpAndSettle();
      expect(started, hasLength(1));
      expect(started.single['style'], style);
      expect(started.single['mood'], vibe);
      expect(started.single['description'], startsWith('$vibe — '));
    });

    testWidgets('dismissing mid-spin does not throw', (t) async {
      await pumpExplore(t);
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-spin')));
      await t.pump(const Duration(seconds: 1));
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(find.text('Spinning…'), findsNothing); // sheet closed
      expect(t.takeException(), isNull);
    });

    testWidgets('View details seeds the landed vibe, not the selected one', (t) async {
      await pumpExplore(t);
      await t.tap(find.text('Moody & Bold').first);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'a'); // search ignores the vibe
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-spin')));
      await settle(t);
      final vibe = landedVibe(t);
      final style = resultStyle(t);
      await t.tap(find.text('View details'));
      await t.pumpAndSettle();
      await t.tap(find.text('Start a design'));
      await t.pumpAndSettle();
      expect(started, hasLength(1));
      expect(started.single['style'], style);
      expect(started.single['mood'], vibe);
      expect(started.single['description'], startsWith('$vibe — '));
    });

    testWidgets('Spin again spins at once and the wheel gives way to the card', (t) async {
      await pumpExplore(t);
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-spin')));
      await settle(t);
      expect(find.byType(CustomPaint).evaluate().where((e) => e.size == const Size(220, 220)),
          isEmpty); // wheel hidden once the card is up
      await t.tap(find.text('Spin again'));
      await t.pump(const Duration(milliseconds: 500));
      expect(spins, 2);
      expect(find.text('Spinning…'), findsOneWidget);
      await settle(t);
      expect(find.byKey(const Key('surprise-result')), findsOneWidget);
    });

    // 480 wide: the narrowest tried (step 20) where the existing Explore grid does not overflow under the test font.
    testWidgets('reduced motion shows the result without animating', (t) async {
      await pumpExplore(t, reduced: true, size: const Size(480, 667));
      await t.tap(find.byKey(const Key('surprise-me')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('surprise-spin')));
      await t.pump();
      expect(find.byKey(const Key('surprise-result')), findsOneWidget);
      // The action buttons are fully on screen with no scrolling needed.
      final rect = t.getRect(find.text('Start design with this'));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(667));
      final scroll = find.descendant(
          of: find.byType(BottomSheet), matching: find.byType(Scrollable));
      expect(t.state<ScrollableState>(scroll).position.maxScrollExtent, 0);
      expect(t.takeException(), isNull);
    });
  });
}

class _CountingRandom implements Random {
  _CountingRandom(this._r, this._onDouble);
  final Random _r;
  final void Function() _onDouble;
  @override
  bool nextBool() => _r.nextBool();
  @override
  double nextDouble() {
    _onDouble();
    return _r.nextDouble();
  }

  @override
  int nextInt(int max) => _r.nextInt(max);
}
