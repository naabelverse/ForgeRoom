import 'package:intl/intl.dart';

final _number = RegExp(r'\d[\d,]*(\.\d+)?');

/// First number in a price string, commas removed: "RM 1,299.00" → 1299.
/// Null when there is none.
double? parsePrice(String? text) {
  if (text == null) return null;
  final m = _number.firstMatch(text);
  return m == null ? null : double.tryParse(m.group(0)!.replaceAll(',', ''));
}

/// "2,000" for 2000, "1,299.50" for 1299.5: sen only when there are any.
String _amount(num n) => NumberFormat(n == n.roundToDouble() ? '#,##0' : '#,##0.00').format(n);

/// "RM 2,000" for 2000.
String formatRm(num amount) => 'RM ${_amount(amount)}';

/// AW (run 12): IKEA sends "RM349" and totals read "RM 552", so every price
/// shown goes through here: "RM349" → "RM 349". Text without a number stays.
String showPrice(String price) {
  final v = parsePrice(price);
  return v == null ? price : formatRm(v);
}

/// Sums retailer price strings such as "RM 1,299" or "RM2,499.00" into one
/// figure with the first price's currency prefix ("RM 3,846"). Null when no
/// price parses.
String? formatEstimatedTotal(Iterable<String?> prices) {
  String? currency;
  double sum = 0;
  var parsed = 0;
  for (final p in prices) {
    final v = parsePrice(p);
    if (v == null) continue;
    currency ??= p!.substring(0, _number.firstMatch(p)!.start).trim();
    sum += v;
    parsed++;
  }
  if (parsed == 0) return null;
  final amount = _amount(sum);
  return currency!.isEmpty ? amount : '$currency $amount';
}

/// Compares the summed priced pieces with a budget. Null when there is no
/// budget or no price parses; unpriced pieces are ignored.
({bool over, String text})? checkBudget(
    int? budgetRm, Iterable<String?> prices) {
  if (budgetRm == null) return null;
  double sum = 0;
  var parsed = 0;
  for (final p in prices) {
    final v = parsePrice(p);
    if (v == null) continue;
    sum += v;
    parsed++;
  }
  if (parsed == 0) return null;
  final budget = formatRm(budgetRm);
  if (sum <= budgetRm) {
    return (over: false, text: 'Within your $budget budget');
  }
  return (
    over: true,
    text: '${formatRm(sum - budgetRm)} over your $budget budget'
  );
}

/// Scales the plan's per-piece price caps down in proportion when they add up
/// to more than [budgetRm], so the picker can't overspend because the AI did.
/// Null caps stay null; unchanged when there is no budget or the caps fit.
List<double?> fitCaps(List<double?> caps, int? budgetRm) {
  final sum = caps.whereType<double>().fold<double>(0, (a, b) => a + b);
  if (budgetRm == null || sum <= budgetRm) return caps;
  final k = budgetRm / sum;
  return [for (final c in caps) c == null ? null : c * k];
}
