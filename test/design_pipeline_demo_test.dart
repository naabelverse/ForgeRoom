import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.testLoad(); // AppConstants reads API_BASE_URL via dotenv

  test('photo is sent to /vlm and a 503 (no AI key) yields a demo report',
      () async {
    Map<String, dynamic>? vlmBody;
    final backend = MockClient((req) async {
      if (req.url.path == '/api/ai/vlm') vlmBody = jsonDecode(req.body);
      return http.Response('{"error":"AI provider not configured"}', 503);
    });

    final p = DesignFlowProvider(auth: AuthService())
      ..setPhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF]));
    await http.runWithClient(p.runDesignPipeline, () => backend);

    expect(p.error, isNull);
    expect(p.stage, DesignFlowStage.done);
    expect(vlmBody?['image'], base64Encode([0xFF, 0xD8, 0xFF]));
    expect(vlmBody?['prompt'], contains('Furniture and objects'));
    expect(p.report!.isDemo, isTrue);
    expect(p.report!.vlmAnalysis, startsWith('Demo analysis'));
  });

  // The plan may still list pieces to keep; the render keeps them only when
  // the user's "About the room" text asked for it.
  Future<String?> renderPrompt(String description) async {
    String? prompt;
    Map<String, dynamic> claude(String text) => {
          'content': [
            {'type': 'text', 'text': text}
          ]
        };
    final backend = MockClient((req) async {
      switch (req.url.path) {
        case '/api/ai/vlm':
          return http.Response(jsonEncode(claude('Grey sofa on the back wall.')), 200);
        case '/api/ai/llm':
          return http.Response(
              jsonEncode(claude(jsonEncode({
                'title': 'T',
                'keepItems': ['grey fabric sofa'],
                'furnitureKeywords': [],
              }))),
              200);
        case '/api/ai/image':
          prompt = jsonDecode(req.body)['prompt'];
          return http.Response('{}', 500);
      }
      return http.Response('{}', 503);
    });
    final p = DesignFlowProvider(auth: AuthService())
      ..setPhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF]))
      ..setDescription(description);
    await http.runWithClient(p.runDesignPipeline, () => backend);
    expect(p.error, isNull);
    return prompt;
  }

  test('no keep request in the description clears the whole room', () async {
    final prompt = await renderPrompt('');
    expect(prompt, contains('Remove everything in it that is not part of the building'));
    expect(prompt, isNot(contains('grey fabric sofa')));
  });

  test('a keep request in the description keeps that piece', () async {
    final prompt = await renderPrompt('Please keep my grey sofa.');
    expect(prompt, contains('Keep these existing pieces from it, with the same shape and size: grey fabric sofa'));
  });
}
