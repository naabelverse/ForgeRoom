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
}
