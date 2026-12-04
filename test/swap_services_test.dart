import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/furniture_product.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/billing_service.dart';
import 'package:forgeroom/services/image_gen_service.dart';
import 'package:forgeroom/services/storage_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  dotenv.testLoad();
  final design = {'design': {'_id': 'd1', 'title': 'Swapped'}};

  test('swapPiece PATCHes the swap route and parses the design', () async {
    late http.Request seen;
    final client = MockClient((req) async {
      seen = req;
      return http.Response(jsonEncode(design), 200);
    });
    final d = await http.runWithClient(
        () => StorageService(AuthService()).swapPiece('d1', 2, 1), () => client);
    expect(seen.method, 'PATCH');
    expect(seen.url.path, '/api/designs/d1/furniture/2/swap');
    expect(jsonDecode(seen.body), {'alternative': 1});
    expect(d.title, 'Swapped');
  });

  test('setRender PATCHes the render route; non-200 throws', () async {
    late http.Request seen;
    var status = 200;
    final client = MockClient((req) async {
      seen = req;
      return http.Response(jsonEncode(design), status);
    });
    final d = await http.runWithClient(
        () => StorageService(AuthService()).setRender('d1', 'https://x/y.png'), () => client);
    expect(seen.method, 'PATCH');
    expect(seen.url.path, '/api/designs/d1/render');
    expect(jsonDecode(seen.body), {'generatedImageUrl': 'https://x/y.png'});
    expect(d.id, 'd1');
    status = 404;
    await expectLater(
        http.runWithClient(
            () => StorageService(AuthService()).setRender('d1', 'u'), () => client),
        throwsException);
  });

  test('startGeneration(rerender: true) sends rerender', () async {
    final bodies = <String>[];
    final client = MockClient((req) async {
      bodies.add(req.body);
      return http.Response('{"generationId":"g1"}', 201);
    });
    await http.runWithClient(() async {
      final b = BillingService(AuthService());
      await b.startGeneration();
      await b.startGeneration(rerender: true);
    }, () => client);
    expect(bodies[0], '');
    expect(jsonDecode(bodies[1]), {'rerender': true});
  });

  test('swapInRender sends image and ikea refs and returns the bytes', () async {
    late Map sent;
    final client = MockClient((req) async {
      sent = jsonDecode(req.body);
      return http.Response(
          jsonEncode({'data': [{'b64_json': base64Encode([9, 8, 7])}]}), 200);
    });
    const oldP = FurnitureProduct(name: 'Old sofa', retailer: 'IKEA Malaysia');
    const newP = FurnitureProduct(
        name: 'New sofa', imageUrl: 'https://www.ikea.com/n.jpg', retailer: 'IKEA Malaysia');
    final out = await http.runWithClient(
        () => ImageGenService(AuthService()).swapInRender(
            render: Uint8List.fromList([1, 2, 3]), oldPiece: oldP, newPiece: newP),
        () => client);
    expect(out, [9, 8, 7]);
    expect(sent['image'], base64Encode([1, 2, 3]));
    expect(sent['refs'], ['https://www.ikea.com/n.jpg']);
    expect(sent['prompt'], contains('replace the Old sofa'));
  });

  test('FurnitureProduct round-trips alternatives through JSON', () {
    const p = FurnitureProduct(name: 'A', retailer: 'IKEA Malaysia', alternatives: [
      FurnitureProduct(name: 'B', price: 'RM2', retailer: 'IKEA Malaysia')
    ]);
    final back = FurnitureProduct.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(back.alternatives.single.name, 'B');
    expect(back.alternatives.single.price, 'RM2');
    expect(p.copyWith(bought: true).alternatives.length, 1);
  });
}
