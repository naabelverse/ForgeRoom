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

  // 2026-12-17: renders must suit a Malaysian home (no fireplace or radiator).
  test('generateRoomImage prompt sets a Malaysian home and keeps grilles', () async {
    late Map sent;
    final client = MockClient((req) async {
      sent = jsonDecode(req.body);
      return http.Response(jsonEncode({'data': []}), 200);
    });
    await http.runWithClient(
        () => ImageGenService(AuthService()).generateRoomImage(
            style: 'Rustic', roomType: 'Bedroom', description: '',
            lengthM: 3, widthM: 3, heightM: 2.7,
            roomPhoto: Uint8List.fromList([1])),
        () => client);
    expect(sent['prompt'], contains('This is a home in Malaysia'));
    expect(sent['prompt'], contains('never add a fireplace, radiator, space heater'));
    // Permanent parts of the room are kept, not redrawn.
    final p = sent['prompt'] as String;
    expect(p, contains('Edit this room; do not build a new one'));
    expect(p, contains('frames and grilles, doors and door frames'));
    expect(p, contains('Never add, move, resize or remove any of them'));
    expect(p, contains('palette is for the furniture, textiles and decor only'));
    expect(p, isNot(contains('wide-angle')));
    // Run E (2026-12-17): the sofa stood in front of a window and hid a socket.
    expect(p, contains('No piece stands in front of any part of a window, including its lower half'));
    expect(p, contains('Every socket and switch stays visible, with no furniture in front of it'));
    // No brief: nothing permanent may change.
    expect(p, isNot(contains('unless the brief')));

    // A brief that asks for a change lets only that part change.
    await http.runWithClient(
        () => ImageGenService(AuthService()).generateRoomImage(
            style: 'Rustic', roomType: 'Bedroom', description: 'Paint the walls sage',
            lengthM: 3, widthM: 3, heightM: 2.7,
            roomPhoto: Uint8List.fromList([1])),
        () => client);
    final q = sent['prompt'] as String;
    expect(q, contains('unless the brief explicitly asks to change one: then change only that part'));
    expect(q, contains('unless the brief asks for new wall or floor colours'));
    expect(q, contains('Brief: Paint the walls sage.'));
  });

  // 2026-12-17: the render showed armchairs that were not in the shopping list.
  test('generateRoomImage shows the shopping list only, photo or not', () async {
    late Map sent;
    final client = MockClient((req) async {
      sent = jsonDecode(req.body);
      return http.Response(jsonEncode({'data': []}), 200);
    });
    await http.runWithClient(
        () => ImageGenService(AuthService()).generateRoomImage(
            style: 'Rustic', roomType: 'Living room', description: '',
            lengthM: 6, widthM: 5, heightM: 3,
            roomPhoto: Uint8List.fromList([1]),
            products: const [
              FurnitureProduct(name: 'KIVIK sofa', imageUrl: 'https://www.ikea.com/k.jpg', retailer: 'IKEA Malaysia'),
              FurnitureProduct(name: 'Side Table', retailer: 'Search on IKEA Malaysia'),
            ],
            layout: ['Put two armchairs by the window.']),
        () => client);
    final p = sent['prompt'] as String;
    expect(p, contains('reference images, matching their shape, colour and material: KIVIK sofa.'));
    expect(p, contains('Also add: Side Table.'));
    // Run C (2026-12-17): an unlisted floor lamp from the layout still showed.
    expect(p, contains('no other furniture or lamps (floor, table or pendant), even if the layout below names them'));
    expect(sent['refs'], ['https://www.ikea.com/k.jpg']);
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
