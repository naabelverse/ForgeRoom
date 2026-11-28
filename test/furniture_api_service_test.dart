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
}
