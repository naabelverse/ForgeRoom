import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/design_report.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/utils/shopping_list.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

DesignReport d(String? id, List<(String, String?, bool)> pieces) => DesignReport(
      id: id,
      title: 'Design $id',
      roomType: 'Living room',
      style: 'Modern',
      description: '',
      dimensions: RoomDimensions.fromJson(const {}),
      vlmAnalysis: '',
      layoutRecommendations: const [],
      colorPalette: const [],
      decorationIdeas: const [],
      furniture: [
        for (final p in pieces)
          FurnitureProduct(name: p.$1, price: p.$2, retailer: 'IKEA', bought: p.$3),
      ],
    );

Future<DesignFlowProvider> providerWith(List<DesignReport> history) async {
  dotenv.testLoad(fileInput: '');
  SharedPreferences.setMockInitialValues({});
  final auth = AuthService();
  await auth.loadSession();
  return DesignFlowProvider(auth: auth)..history = history;
}

void main() {
  test('splits pieces into to buy and bought per design, skipping unsaved and empty designs', () {
    final l = buildShoppingList([
      d('a', [('Sofa', 'RM 499', false), ('Rug', 'RM 149', true)]),
      d(null, [('X', 'RM 1', false)]),
      d('b', []),
      d('c', [('Shelf', 'RM 199', true)]),
    ]);
    expect(l.toBuyCount, 1);
    expect(l.boughtCount, 2);
    expect(l.toBuy.map((g) => g.design.id), ['a']);
    expect(l.bought.map((g) => g.design.id), ['a', 'c']);
    expect(l.toBuy.single.pieces.single.index, 0);
    expect(l.bought.first.pieces.single.index, 1);
    expect(l.toBuy.single.boughtCount, 1);
    expect(l.toBuy.single.total, 2);
    expect(l.toBuy.single.toGo, 'RM 499');
    expect(l.leftToSpend, 'RM 499');
  });

  test('an unpriced unbought piece adds "+"; nothing parseable gives null', () {
    expect(buildShoppingList([d('a', [('Sofa', 'RM 499', false), ('Lamp', null, false)])]).leftToSpend, 'RM 499+');
    final none = buildShoppingList([d('a', [('Lamp', null, false), ('Rug', 'Search on IKEA', false)])]);
    expect(none.leftToSpend, isNull);
    expect(none.toBuy.single.toGo, isNull);
  });

  test('FurnitureProduct bought round-trips through JSON and defaults to false', () {
    expect(FurnitureProduct.fromJson({'name': 'Sofa', 'retailer': 'IKEA'}).bought, isFalse);
    final p = FurnitureProduct.fromJson({'name': 'Sofa', 'retailer': 'IKEA', 'bought': true});
    expect(p.bought, isTrue);
    expect(p.toJson()['bought'], isTrue);
  });

  test('setBought reverts and returns false when the server fails', () async {
    final provider = await providerWith([d('a', [('Sofa', 'RM 499', false)])]);
    final ok = await http.runWithClient(
      () => provider.setBought(provider.history.first, 0, true),
      () => MockClient((_) async => http.Response('{"error":"Design not found"}', 404)),
    );
    expect(ok, isFalse);
    expect(provider.history.first.furniture.first.bought, isFalse);
    expect(provider.error, contains('Design not found'));
  });

  test('overlapping failed setBought calls each revert only their own piece', () async {
    final provider = await providerWith([d('a', [('Sofa', 'RM 1', false), ('Rug', 'RM 2', false)])]);
    provider.report = d('other', [('Lamp', 'RM 3', true)]);
    await http.runWithClient(
      () async {
        final h = provider.history.first;
        final f1 = provider.setBought(h, 0, true);
        final f2 = provider.setBought(h, 1, true);
        expect(provider.history.first.furniture.every((p) => p.bought), isTrue);
        expect(await f1, isFalse);
        expect(await f2, isFalse);
      },
      () => MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return http.Response('{"error":"x"}', 500);
      }),
    );
    expect(provider.history.first.furniture.any((p) => p.bought), isFalse);
    expect(provider.report!.furniture.single.bought, isTrue);
  });

  test('setBought keeps the change when the server answers 200', () async {
    final provider = await providerWith([d('a', [('Sofa', 'RM 499', false)])]);
    final ok = await http.runWithClient(
      () => provider.setBought(provider.history.first, 0, true),
      () => MockClient((req) async {
        expect(req.method, 'PATCH');
        expect(req.url.path, '/api/designs/a/furniture/0/bought');
        expect(jsonDecode(req.body), {'bought': true});
        return http.Response('{"design":{}}', 200);
      }),
    );
    expect(ok, isTrue);
    expect(provider.history.first.furniture.first.bought, isTrue);
  });
}
