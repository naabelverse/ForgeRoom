import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import '../utils/prompt_builder.dart';

class LlmDesignDraft {
  final String title;
  final List<String> layoutRecommendations;
  final List<Map<String, String>> colorPalette;
  final List<String> decorationIdeas;
  final List<String> furnitureKeywords;

  LlmDesignDraft({
    required this.title,
    required this.layoutRecommendations,
    required this.colorPalette,
    required this.decorationIdeas,
    required this.furnitureKeywords,
  });

  factory LlmDesignDraft.fromJson(Map<String, dynamic> j) => LlmDesignDraft(
        title: j['title']?.toString() ?? 'Your Design',
        layoutRecommendations: List<String>.from(
            (j['layoutRecommendations'] ?? []).map((e) => e.toString())),
        colorPalette: List<Map<String, dynamic>>.from(
                (j['colorPalette'] ?? []).map((e) => Map<String, dynamic>.from(e)))
            .map((e) => {
                  'name': e['name']?.toString() ?? '',
                  'hex': e['hex']?.toString() ?? '#000000',
                })
            .toList(),
        decorationIdeas: List<String>.from(
            (j['decorationIdeas'] ?? []).map((e) => e.toString())),
        furnitureKeywords: List<String>.from(
            (j['furnitureKeywords'] ?? []).map((e) => e.toString())),
      );
}

class LlmService {
  Future<LlmDesignDraft> generateDesign({
    required String vlmAnalysis,
    required String userDescription,
    required double lengthM,
    required double widthM,
    required double heightM,
    required String style,
    required String roomType,
  }) async {
    final apiKey = AppConstants.anthropicApiKey;
    final prompt = PromptBuilder.designPrompt(
      vlmAnalysis: vlmAnalysis,
      userDescription: userDescription,
      lengthM: lengthM,
      widthM: widthM,
      heightM: heightM,
      style: style,
      roomType: roomType,
    );

    if (apiKey.isEmpty) {
      return _mockDraft(style: style, roomType: roomType);
    }

    final res = await http.post(
      Uri.parse('https://api.anthropic.com/v1/messages'),
      headers: {
        'Content-Type': 'application/json',
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
      },
      body: jsonEncode({
        'model': AppConstants.llmModel,
        'max_tokens': 1500,
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }),
    );

    if (res.statusCode != 200) {
      throw Exception('LLM request failed (${res.statusCode}): ${res.body}');
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final content = (body['content'] as List?) ?? const [];
    if (content.isEmpty) throw Exception('Empty LLM response.');
    final text = (content.first as Map<String, dynamic>)['text']?.toString() ?? '';
    return _parseJsonDraft(text);
  }

  LlmDesignDraft _parseJsonDraft(String raw) {
    final start = raw.indexOf('{');
    final end = raw.lastIndexOf('}');
    if (start < 0 || end <= start) {
      throw Exception('LLM did not return JSON.');
    }
    final jsonStr = raw.substring(start, end + 1);
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    return LlmDesignDraft.fromJson(decoded);
  }

  LlmDesignDraft _mockDraft({required String style, required String roomType}) =>
      LlmDesignDraft(
        title: '$style $roomType refresh',
        layoutRecommendations: [
          'Anchor the bed (or sofa) against the longest unbroken wall to free up floor space.',
          'Place the desk perpendicular to the window for natural daylight without screen glare.',
          'Use a low-pile rug under the main seating area to define the zone without permanent flooring changes.',
          'Keep walking paths at least 80cm wide between major furniture pieces.',
          'Mount shelving on freestanding ladder units to avoid drilling rental walls.',
        ],
        colorPalette: [
          {'name': 'Warm Cream', 'hex': '#F5EFE6'},
          {'name': 'Forge Amber', 'hex': '#D18B43'},
          {'name': 'Soft Charcoal', 'hex': '#3A3A3A'},
          {'name': 'Sage Green', 'hex': '#A8B79F'},
          {'name': 'Linen White', 'hex': '#FAF7F2'},
        ],
        decorationIdeas: [
          'Drape sheer linen curtains using a tension rod — no drilling required.',
          'Layer two area rugs of different textures to add visual depth.',
          'Use peel-and-stick wall hooks for plants and small artwork.',
          'Add a tall floor mirror against a wall to amplify daylight.',
          'Group three indoor plants of varying heights near the window for a focal corner.',
        ],
        furnitureKeywords: [
          'single bed frame',
          'wooden study desk',
          'floor lamp',
          'storage ottoman',
          'ladder shelf',
          'area rug',
        ],
      );
}