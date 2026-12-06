import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/storage_service.dart';

class _Upload extends StorageService {
  _Upload() : super(AuthService());
  @override
  Future<String?> uploadImage(Uint8List bytes, {String contentType = 'image/png', bool private = false}) async => 'https://x/r.png';
}

const _free =
    '{"plan":"free","quota":3,"used":1,"remaining":2,"resetsAt":null,"proUntil":null,"price":"RM9.90","paymentsEnabled":true,"canBuy":true}';

// Answers the ticket and billing calls every pipeline run makes.
http.Response? billingRoutes(http.Request req) {
  if (req.url.path == '/api/ai/generations') {
    return http.Response('{"generationId":"g1","billing":$_free}', 201);
  }
  if (req.url.path == '/api/billing/me') return http.Response(_free, 200);
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  dotenv.testLoad(); // AppConstants reads API_BASE_URL via dotenv

  // Run 7 (farid): leaving a result with back (not X) kept stage == done, so
  // the next Generate's loading screen saw "done" before the pipeline reset
  // it and jumped to an empty "No design generated." page.
  for (final stale in [DesignFlowStage.done, DesignFlowStage.error, DesignFlowStage.quotaExceeded]) {
    test('a new run leaves a stale $stale before its first await', () async {
      final p = DesignFlowProvider(auth: AuthService())..stage = stale;
      final run = http.runWithClient(p.runDesignPipeline,
          () => MockClient((req) async => billingRoutes(req) ?? http.Response('{}', 503)));
      expect(p.stage, DesignFlowStage.analyzingImage); // synchronously, before the loading screen builds
      await run;
    });
  }

  test('photo is sent to /vlm and a 503 (no AI key) yields a demo report',
      () async {
    Map<String, dynamic>? vlmBody;
    final seen = <String>[];
    final backend = MockClient((req) async {
      final b = billingRoutes(req);
      if (b != null) return b;
      if (req.url.path == '/api/ai/vlm' || req.url.path == '/api/ai/llm') {
        seen.add(req.headers['X-Generation-Id'] ?? '');
      }
      if (req.url.path == '/api/ai/vlm') vlmBody = jsonDecode(req.body);
      return http.Response('{"error":"AI provider not configured"}', 503);
    });

    final p = DesignFlowProvider(auth: AuthService())
      ..setPhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF]));
    await http.runWithClient(p.runDesignPipeline, () => backend);

    expect(p.error, isNull);
    expect(p.stage, DesignFlowStage.done);
    expect(seen, ['g1', 'g1']);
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
      final b = billingRoutes(req);
      if (b != null) return b;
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

  test('a 402 from generations ends in quotaExceeded with no AI call', () async {
    final paths = <String>[];
    final backend = MockClient((req) async {
      paths.add(req.url.path);
      if (req.url.path == '/api/ai/generations') {
        return http.Response(
            '{"error":"x","code":"quota_exceeded","billing":${_free.replaceFirst('"remaining":2', '"remaining":0')}}',
            402);
      }
      return http.Response(_free, 200);
    });
    final auth = AuthService();
    final p = DesignFlowProvider(auth: auth);
    await http.runWithClient(p.runDesignPipeline, () => backend);
    expect(p.stage, DesignFlowStage.quotaExceeded);
    expect(p.billingState!.isOut, isTrue);
    expect(paths.where((x) => x.startsWith('/api/ai/') && x != '/api/ai/generations'), isEmpty);
    expect(auth.generationId, isNull);
  });

  test('a 403 generation_invalid shows the server message, not JSON', () async {
    final backend = MockClient((req) async {
      final b = billingRoutes(req);
      if (b != null) return b;
      return http.Response(
          '{"error":"This design session expired. Please close and reopen the app.","code":"generation_invalid"}',
          403);
    });
    final p = DesignFlowProvider(auth: AuthService())
      ..setPhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF]));
    await http.runWithClient(p.runDesignPipeline, () => backend);
    expect(p.stage, DesignFlowStage.error);
    expect(p.error, contains('close and reopen'));
    expect(p.error, isNot(contains('{')));
  });

  // Run 24 (AE): OpenAI refused the picture. The result says so, the design is
  // given back (server side), and one retry on the same ticket may fix it.
  test('a failed picture allows one retry on the same ticket', () async {
    var imageCalls = 0;
    final ids = <String?>[];
    final backend = MockClient((req) async {
      final b = billingRoutes(req);
      if (b != null) return b;
      if (req.url.path == '/api/ai/image') {
        ids.add(req.headers['X-Generation-Id']);
        return ++imageCalls == 1
            ? http.Response('{"error":{"code":"insufficient_quota"}}', 429)
            : http.Response(jsonEncode({'data': [{'b64_json': base64Encode([1, 2, 3])}]}), 200);
      }
      return http.Response('{}', 503);
    });
    final p = DesignFlowProvider(auth: AuthService(), storage: _Upload());
    await http.runWithClient(p.runDesignPipeline, () => backend);
    expect(p.stage, DesignFlowStage.done);
    expect(p.report!.generatedImageUrl, isNull);
    expect(p.canRetryRender, isTrue);
    expect(p.renderRefunded, isTrue);

    expect(await http.runWithClient(p.retryRender, () => backend), isTrue);
    expect(p.report!.generatedImageUrl, 'https://x/r.png');
    expect(p.renderRefunded, isFalse);
    expect(p.canRetryRender, isFalse); // one retry only
    expect(ids, ['g1', 'g1']);
  });
}
