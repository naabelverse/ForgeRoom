import 'package:intl/intl.dart';

/// Sums retailer price strings such as "RM 1,299" or "RM2,499.00" into one
/// figure with the first price's currency prefix ("RM 3,846"). Null when no
/// price parses.
String? formatEstimatedTotal(Iterable<String?> prices) {
  final number = RegExp(r'\d[\d,]*(\.\d+)?');
  String? currency;
  double sum = 0;
  var parsed = 0;
  for (final p in prices) {
    if (p == null) continue;
    final m = number.firstMatch(p);
    final v =
        m == null ? null : double.tryParse(m.group(0)!.replaceAll(',', ''));
    if (v == null) continue;
    currency ??= p.substring(0, m!.start).trim();
    sum += v;
    parsed++;
  }
  if (parsed == 0) return null;
  final amount = NumberFormat('#,##0.##').format(sum);
  return currency!.isEmpty ? amount : '$currency $amount';
}
