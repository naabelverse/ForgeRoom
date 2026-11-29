import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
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

  test('pickSurprise never repeats the last pick', () {
    final r = Random(1);
    const pool = ['Industrial', 'Dark Academia', 'Art Deco'];
    for (var n = 0; n < 50; n++) {
      expect(pickSurprise(pool, last: 'Art Deco', random: r), isNot('Art Deco'));
    }
    expect(pickSurprise(['Rustic'], last: 'Rustic', random: r), 'Rustic');
  });
}
