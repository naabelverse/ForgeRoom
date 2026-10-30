import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import '../utils/prompt_builder.dart';
import 'auth_service.dart';

class VlmService {
  VlmService(this._auth);
  final AuthService _auth;

  Future<String> analyzeRoom({required Uint8List imageBytes}) async {
    final base64Image = base64Encode(imageBytes);

    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/ai/vlm'),
      headers: _auth.authHeaders(),
      body: jsonEncode({
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': PromptBuilder.vlmAnalysisPrompt()},
              {
                'type': 'image_url',
                'image_url': {'url': 'data:image/jpeg;base64,$base64Image'},
              },
            ],
          },
        ],
      }),
    );

    // 503: the backend has no OpenAI key configured.
    if (res.statusCode == 503) return _mockAnalysis();
    if (res.statusCode != 200) {
      throw Exception('VLM request failed (${res.statusCode}): ${res.body}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final choices = (body['choices'] as List?) ?? const [];
    if (choices.isEmpty) throw Exception('Empty VLM response.');
    final msg = (choices.first as Map<String, dynamic>)['message'] as Map<String, dynamic>?;
    return msg?['content']?.toString().trim() ?? '';
  }

  String _mockAnalysis() => '''
A medium-sized bedroom with light cream walls and a window on the longer wall.
A single bed is centered against the wall opposite the window, with a small wooden desk in the corner.
Lighting is mostly natural during the day, with a single warm-toned ceiling fixture.
The room is rectangular with no apparent sloped ceiling or awkward corners.
Floor appears to be light timber laminate; ceiling is plain white.
''';
}