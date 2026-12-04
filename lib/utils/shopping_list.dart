import '../models/design_report.dart';
import '../models/furniture_product.dart';
import 'price_format.dart';

class ShoppingPiece {
  final DesignReport design;
  final int index;
  const ShoppingPiece(this.design, this.index);
  FurnitureProduct get product => design.furniture[index];
}

class ShoppingGroup {
  final DesignReport design;
  final List<ShoppingPiece> pieces;
  final int boughtCount;
  final int total;
  final String? toGo;
  const ShoppingGroup(this.design, this.pieces, this.boughtCount, this.total, this.toGo);
}

class ShoppingList {
  final List<ShoppingGroup> toBuy;
  final List<ShoppingGroup> bought;
  final int toBuyCount;
  final int boughtCount;
  final String? leftToSpend;
  const ShoppingList(this.toBuy, this.bought, this.toBuyCount, this.boughtCount, this.leftToSpend);
}

/// Sum of unbought prices, with "+" when some unbought piece has no price.
String? _remaining(Iterable<ShoppingPiece> unbought) {
  final prices = unbought.map((p) => p.product.price).toList();
  final sum = formatEstimatedTotal(prices);
  if (sum == null) return null;
  return prices.any((p) => p == null) ? '$sum+' : sum;
}

ShoppingList buildShoppingList(List<DesignReport> designs) {
  final toBuy = <ShoppingGroup>[];
  final bought = <ShoppingGroup>[];
  final allUnbought = <ShoppingPiece>[];
  for (final design in designs) {
    if (design.id == null || design.furniture.isEmpty) continue;
    final pieces = [
      for (var i = 0; i < design.furniture.length; i++) ShoppingPiece(design, i),
    ];
    final unbought = pieces.where((p) => !p.product.bought).toList();
    final done = pieces.where((p) => p.product.bought).toList();
    allUnbought.addAll(unbought);
    ShoppingGroup group(List<ShoppingPiece> ps) =>
        ShoppingGroup(design, ps, done.length, pieces.length, _remaining(unbought));
    if (unbought.isNotEmpty) toBuy.add(group(unbought));
    if (done.isNotEmpty) bought.add(group(done));
  }
  return ShoppingList(
    toBuy,
    bought,
    allUnbought.length,
    bought.fold(0, (n, g) => n + g.pieces.length),
    _remaining(allUnbought),
  );
}
