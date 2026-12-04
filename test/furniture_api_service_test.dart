import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/furniture_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  dotenv.testLoad(); // AppConstants reads API_BASE_URL via dotenv

  test('a keyword whose search fails (quota spent) becomes an IKEA search link', () async {
    final client = MockClient((req) async {
      if (req.url.queryParameters['keyword'] == 'sofa') {
        return http.Response(
            jsonEncode({
              'products': [
                {'name': 'KIVIK sofa', 'image': 'https://www.ikea.com/a.jpg', 'price': 'RM449', 'url': 'https://www.ikea.com/p'}
              ]
            }),
            200);
      }
      return http.Response('{"error":"Furniture search failed"}', 429);
    });

    final results = await http.runWithClient(
        () => FurnitureApiService(AuthService()).searchProducts(['sofa', 'floor lamp']),
        () => client);

    expect(results.map((p) => p.name), ['KIVIK sofa', 'Floor Lamp']);
    expect(results[0].price, 'RM449');
    expect(results[1].retailerLink, 'https://www.ikea.com/my/en/search/?q=floor%20lamp');
    expect(results[1].price, isNull);
    expect(results[1].imageUrl, isNull);
  });

  test('the finish picks the matching IKEA result, else the top one', () async {
    final client = MockClient((req) async => http.Response(
        jsonEncode({
          'products': [
            {'name': 'LACK Coffee table', 'url': 'https://www.ikea.com/my/en/p/lack-coffee-table-black-brown-20352987/'},
            {'name': 'BORGEBY Coffee table', 'url': 'https://www.ikea.com/my/en/p/borgeby-coffee-table-birch-veneer-70449402/'},
            {'name': 'LISTERBY Coffee table', 'url': 'https://www.ikea.com/my/en/p/listerby-coffee-table-oak-veneer-30451369/'},
          ]
        }),
        200));

    final results = await http.runWithClient(
        () => FurnitureApiService(AuthService()).searchProducts(
            ['coffee table', 'coffee table', 'coffee table', 'coffee table'],
            finishes: ['light oak', 'birch', '', 'teak']),
        () => client);

    expect(results.map((p) => p.name),
        ['LISTERBY Coffee table', 'BORGEBY Coffee table', 'LACK Coffee table', 'LACK Coffee table']);
  });

  test('a plain rug beats a patterned one in the same colour family', () async {
    // Real IKEA "rug" results (2026-11-30); patterned put first to prove the tie-break.
    final client = MockClient((req) async => http.Response(
        jsonEncode({
          'products': [
            {'name': 'JÄRNVÄG Rug, low pile', 'url': 'https://www.ikea.com/my/en/p/jaernvaeg-rug-low-pile-ornament-pattern-pink-beige-70623076/'},
            {'name': 'STOENSE Rug, low pile', 'url': 'https://www.ikea.com/my/en/p/stoense-rug-low-pile-off-white-00426809/'},
            {'name': 'TIPHEDE Rug, flatwoven', 'url': 'https://www.ikea.com/my/en/p/tiphede-rug-flatwoven-natural-black-80435591/'},
          ]
        }),
        200));

    final results = await http.runWithClient(
        () => FurnitureApiService(AuthService()).searchProducts(
            ['rug', 'rug', 'rug'],
            finishes: ['beige', 'pink', 'patterned beige']),
        () => client);

    expect(results.map((p) => p.name),
        ['STOENSE Rug, low pile', 'JÄRNVÄG Rug, low pile', 'JÄRNVÄG Rug, low pile']);
  });

  test('only a result of the searched type is picked, else the search link', () async {
    // Real IKEA results (production cache 2026-12-03 and a 2026-12-01 design).
    const results = {
      'bedside table': [
        {'name': 'MALM Chest of 2 drawers', 'url': 'https://www.ikea.com/my/en/p/malm-chest-of-2-drawers-black-brown-50354621/'},
        {'name': 'NESNA Bedside table', 'url': 'https://www.ikea.com/my/en/p/nesna-bedside-table-bamboo-20247128/'},
      ],
      'storage box': [
        {'name': 'KOSINGEN Box', 'url': 'https://www.ikea.com/my/en/p/kosingen-box-light-grey-10625832/'},
      ],
      'curtains': [
        {'name': 'BENGTA Block-out curtain, 1 piece', 'url': 'https://www.ikea.com/my/en/p/bengta-block-out-curtain-1-piece-beige-with-heading-tape-50602150/'},
      ],
      'fountain': [
        {'name': 'IKEA 365+ Water bottle', 'url': 'https://www.ikea.com/my/en/p/ikea-365-water-bottle-dark-grey-00480014/'},
      ],
    };
    final client = MockClient((req) async => http.Response(
        jsonEncode({'products': results[req.url.queryParameters['keyword']]}), 200));

    final picked = await http.runWithClient(
        () => FurnitureApiService(AuthService()).searchProducts(results.keys.toList()),
        () => client);

    expect(picked.map((p) => p.name),
        ['NESNA Bedside table', 'KOSINGEN Box', 'BENGTA Block-out curtain, 1 piece', 'Fountain']);
    expect(picked.last.retailerLink, 'https://www.ikea.com/my/en/search/?q=fountain');
  });

  Future<List<String>> pick(List<Map<String, String>> products, List<String> finishes,
      List<double?> maxPrices) async {
    final client = MockClient(
        (req) async => http.Response(jsonEncode({'products': products}), 200));
    final r = await http.runWithClient(
        () => FurnitureApiService(AuthService()).searchProducts(
            List.filled(maxPrices.length, 'sofa'),
            finishes: finishes, maxPrices: maxPrices),
        () => client);
    return r.map((p) => p.name).toList();
  }

  final sofas = [
    {'name': 'KIVIK Sofa', 'price': 'RM2,995'},
    {'name': 'FRIHETEN Sofa', 'price': 'RM1,699'},
    {'name': 'KLIPPAN Sofa beige', 'price': 'RM899'},
    {'name': 'GLOSTAD Sofa', 'price': 'RM499'},
    {'name': 'KIVIK Sofa cover'},
  ];

  test('maxPrice keeps pieces under the cap, then the finish picks', () async {
    expect(await pick(sofas, ['beige', '', ''], [1000, 1800, null]),
        ['KLIPPAN Sofa beige', 'FRIHETEN Sofa', 'KIVIK Sofa']);
  });

  test('nothing under the cap takes the cheapest type match', () async {
    expect(await pick(sofas, [], [100]), ['GLOSTAD Sofa']);
  });

  test('accessories (cover, bedspread) never win as the piece under a cap', () async {
    final list = [
      {'name': 'KIVIK Sofa', 'price': 'RM2,995'},
      {'name': 'KIVIK Sofa cover', 'price': 'RM199'},
      {'name': 'GLOSTAD Sofa', 'price': 'RM499'},
    ];
    expect(await pick(list, [], [250]), ['GLOSTAD Sofa']);
    expect(await pick(list, [], [null]), ['KIVIK Sofa']);
  });

  test('a cap with no priced candidate leaves the top type match', () async {
    expect(
        await pick([
          {'name': 'KIVIK Sofa'},
          {'name': 'GLOSTAD Sofa'},
        ], [], [300]),
        ['KIVIK Sofa']);
  });

  test('unpriced candidates lose to a priced one that fits', () async {
    expect(
        await pick([
          {'name': 'KIVIK Sofa cover'},
          {'name': 'GLOSTAD Sofa', 'price': 'RM499'},
        ], [], [600]),
        ['GLOSTAD Sofa']);
  });

  test('a match keeps up to 5 same-type alternatives, no accessories, not itself', () async {
    final names = ['A Sofa', 'B Sofa', 'Sofa cover', 'C Sofa', 'Armchair', 'D Sofa', 'E Sofa', 'F Sofa'];
    final client = MockClient((req) async => http.Response(
        jsonEncode({
          'products': [
            for (final n in names) {'name': n, 'image': 'https://www.ikea.com/x.jpg', 'price': 'RM1'}
          ]
        }),
        200));

    final results = await http.runWithClient(
        () => FurnitureApiService(AuthService()).searchProducts(['sofa']), () => client);

    expect(results.single.name, 'A Sofa');
    expect(results.single.alternatives.map((p) => p.name),
        ['B Sofa', 'C Sofa', 'D Sofa', 'E Sofa', 'F Sofa']);
    expect(results.single.alternatives.first.retailer, 'IKEA Malaysia');
  });

  Future<List<String>> altNames(String keyword, List<String> names) async {
    final client = MockClient((req) async => http.Response(
        jsonEncode({
          'products': [for (final n in names) {'name': n, 'price': 'RM1'}]
        }),
        200));
    final results = await http.runWithClient(
        () => FurnitureApiService(AuthService()).searchProducts([keyword]), () => client);
    return results.single.alternatives.map((p) => p.name).toList();
  }

  test('a lamp base or shade is not offered as a floor lamp', () async {
    expect(
        await altNames('floor lamp',
            ['ÅRSTID Floor lamp', 'SKAFTET Floor lamp base, arched', 'BARLAST Floor lamp', 'Floor lamp shade']),
        ['BARLAST Floor lamp']);
  });

  test('an accessory the keyword asks for is still offered', () async {
    expect(await altNames('cushion cover', ['A Cushion cover', 'B Cushion cover', 'C Cushion cover']),
        ['B Cushion cover', 'C Cushion cover']);
  });
}
