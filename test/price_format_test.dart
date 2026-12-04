import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/utils/price_format.dart';

void main() {
  test('parsePrice reads IKEA price strings', () {
    expect(parsePrice('RM449'), 449);
    expect(parsePrice('RM 1,299.00'), 1299);
    expect(parsePrice(null), isNull);
    expect(parsePrice('Price unavailable'), isNull);
  });
  test('checkBudget says within or over, priced pieces only', () {
    expect(checkBudget(2000, ['RM1,500', 'RM280', null])!.text,
        'Within your RM 2,000 budget');
    expect(checkBudget(2000, ['RM1,500', 'RM280', null])!.over, false);
    final over = checkBudget(2000, ['RM1,800', 'RM320'])!;
    expect(over.over, true);
    expect(over.text, 'RM 120 over your RM 2,000 budget');
    expect(checkBudget(2000, ['RM2,000'])!.over, false); // exactly on budget
    expect(checkBudget(null, ['RM449']), isNull);
    expect(checkBudget(2000, [null, null]), isNull);
  });
}
