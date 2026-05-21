import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import '../utils/prompt_builder.dart';

class VlmService {
  Future<String> analyzeRoom({required File imageFile}) async {
    final apiKey = AppConstants.openAiApiKey;
    if (apiKey.isEmpty) {
      return _mockAnalysis();
    }

    final bytes = await imageFile.readAsBytes();
    final base64Image = base64Encode(bytes);

    final res = await http.post(
      Uri.parse('https://api.openai.com/v1/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: jsonEncode({
        'model': AppConstants.vlmModel,
        'max_tokens': 600,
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