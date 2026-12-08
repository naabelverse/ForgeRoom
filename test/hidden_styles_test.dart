import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/services/hidden_styles.dart';
import 'package:forgeroom/utils/style_catalog.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final hs = HiddenStyles.instance;
  setUpAll(dotenv.testLoad); // AppConstants reads API_BASE_URL via dotenv
  tearDown(() => hs.setHidden(const []));

  test('styles.json equals StyleCatalog.all', () {
    final names = (jsonDecode(File('backend/data/styles.json').readAsStringSync()) as List).cast<String>();
    expect(names, StyleCatalog.all);
  });

  test('load reads the hidden list', () async {
    await hs.load(client: MockClient((_) async => http.Response('{"hidden":["Tropical"]}', 200)));
    expect(hs.isShown('Tropical'), isFalse);
    expect(hs.visible(['Modern', 'Tropical']), ['Modern']);
  });

  test('load keeps everything shown on error', () async {
    final clients = [
      MockClient((_) async => http.Response('boom', 500)),
      MockClient((_) async => throw http.ClientException('down')),
      MockClient((_) async => http.Response('not json', 200)),
    ];
    for (final c in clients) {
      await hs.load(client: c);
      expect(hs.isShown('Tropical'), isTrue);
    }
  });
}
