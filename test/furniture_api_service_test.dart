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

  test('the finish picks the matching IKEA result; no finish keeps the top one, no match links to a search', () async {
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
        ['LISTERBY Coffee table', 'BORGEBY Coffee table', 'LACK Coffee table', 'Teak Coffee Table']);
    // No teak result: a search link for the planned finish, not a mismatched piece.
    expect(results[3].retailerLink, 'https://www.ikea.com/my/en/search/?q=teak%20coffee%20table');
    expect(results[3].imageUrl, isNull);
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
}
