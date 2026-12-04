import 'package:intl/intl.dart';

final _number = RegExp(r'\d[\d,]*(\.\d+)?');

/// First number in a price string, commas removed: "RM 1,299.00" → 1299.
/// Null when there is none.
double? parsePrice(String? text) {
  if (text == null) return null;
  final m = _number.firstMatch(text);
  return m == null ? null : double.tryParse(m.group(0)!.replaceAll(',', ''));
}

/// "RM 2,000" for 2000.
String formatRm(num amount) => 'RM ${NumberFormat('#,##0.##').format(amount)}';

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
  final amount = NumberFormat('#,##0.##').format(sum);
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
