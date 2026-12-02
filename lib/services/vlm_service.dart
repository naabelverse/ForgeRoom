import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../utils/api_error.dart';
import '../utils/constants.dart';
import '../utils/prompt_builder.dart';
import 'auth_service.dart';

class VlmService {
  VlmService(this._auth);
  final AuthService _auth;

  /// Claude vision analysis of the room photo (via the backend proxy).
  Future<String> analyzeRoom({required Uint8List imageBytes}) async {
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/ai/vlm'),
      headers: _auth.authHeaders(),
      body: jsonEncode({
        'prompt': PromptBuilder.vlmAnalysisPrompt(),
        'image': base64Encode(imageBytes),
      }),
    );

    // 503: the backend has no Anthropic key configured.
    if (res.statusCode == 503) return _mockAnalysis();
    if (res.statusCode != 200) {
      throw AuthException(apiErrorMessage(res,
          'Photo analysis failed (${res.statusCode}): ${res.body}'));
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final text = ((body['content'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((b) => b['type'] == 'text')
        .map((b) => b['text'].toString())
        .join('\n')
        .trim();
    if (text.isEmpty) throw Exception('Empty photo analysis.');
    return text;
  }

  String _mockAnalysis() => '''
Demo analysis — not based on your photo.
A medium-sized bedroom with light cream walls and a window on the longer wall.
A single bed is centered against the wall opposite the window, with a small wooden desk in the corner.
Lighting is mostly natural during the day, with a single warm-toned ceiling fixture.
The room is rectangular with no apparent sloped ceiling or awkward corners.
Floor appears to be light timber laminate; ceiling is plain white.
''';
}