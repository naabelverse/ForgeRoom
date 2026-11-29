import 'dart:math';

/// Index (0-5) of the wheel slice under the top pointer when rotated [degrees] clockwise.
int sliceAtPointer(double degrees) => (((-degrees % 360) + 360) % 360 ~/ 60) % 6;

/// Final rotation that lands [slice] under the pointer, at least 4 full turns past [current].
double wheelTarget({required double current, required int slice, required double jitter}) {
  final base = -(slice * 60 + 30 + jitter);
  return base + 360 * ((current + 1440 - base) / 360).ceil();
}

/// Random entry from [pool], avoiding [last] whenever the pool has more than one entry.
String pickSurprise(List<String> pool, {String? last, required Random random}) {
  final candidates = pool.length > 1 ? pool.where((e) => e != last).toList() : pool;
  return candidates[random.nextInt(candidates.length)];
}
