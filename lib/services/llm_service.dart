import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/api_error.dart';
import '../utils/constants.dart';
import '../utils/price_format.dart';
import '../utils/prompt_builder.dart';
import 'auth_service.dart';

class LlmDesignDraft {
  final String title;
  final List<String> layoutRecommendations;
  final List<Map<String, String>> colorPalette;
  final List<String> decorationIdeas;
  final List<String> furnitureKeywords;

  /// Wanted colour/material per keyword (same order, '' = any), used to pick
  /// the matching IKEA result without spending extra searches.
  final List<String> furnitureFinishes;

  /// Max price in RM per keyword (same order), null when not given.
  final List<double?> furnitureMaxPrices;

  /// Existing pieces from the photo that the plan keeps; the render removes the rest.
  final List<String> keepItems;

  /// True when this is canned demo data (backend has no AI key), not a plan
  /// generated from the user's photo and inputs.
  final bool isMock;

  LlmDesignDraft({
    required this.title,
    required this.layoutRecommendations,
    required this.colorPalette,
    required this.decorationIdeas,
    required this.furnitureKeywords,
    this.furnitureFinishes = const [],
    this.furnitureMaxPrices = const [],
    this.keepItems = const [],
    this.isMock = false,
  });

  factory LlmDesignDraft.fromJson(Map<String, dynamic> j) => LlmDesignDraft(
        title: j['title']?.toString() ?? 'Your Design',
        layoutRecommendations: _layout(j),
        colorPalette: List<Map<String, dynamic>>.from(
                (j['colorPalette'] ?? []).map((e) => Map<String, dynamic>.from(e)))
            .map((e) => {
                  'name': e['name']?.toString() ?? '',
                  'hex': e['hex']?.toString() ?? '#000000',
                })
            .toList(),
        decorationIdeas: List<String>.from(
            (j['decorationIdeas'] ?? []).map((e) => e.toString())),
        // Items are {"type", "finish"}; plain strings (older plans) still parse.
        furnitureKeywords: [
          for (final e in (j['furnitureKeywords'] ?? []) as List)
            (e is Map ? e['type'] : e)?.toString() ?? ''
        ],
        furnitureFinishes: [
          for (final e in (j['furnitureKeywords'] ?? []) as List)
            (e is Map ? e['finish'] : null)?.toString() ?? ''
        ],
        furnitureMaxPrices: [
          for (final e in (j['furnitureKeywords'] ?? []) as List)
            _maxPrice(e is Map ? e['maxPrice'] : null)
        ],
        // Items are {"item", "placement"}; plain strings (older plans) still parse.
        keepItems: [
          for (final e in (j['keepItems'] ?? []) as List)
            if ('${e is Map ? e['item'] : e}'.trim() case final s when s.isNotEmpty && s != 'null') s
        ],
      );

  /// The layout is built from each piece's own placement, kept pieces first,
  /// then the first 4 pieces to buy (the ones the shopping list searches), so
  /// it can never name furniture the user will not buy or keep. Older plans
  /// with a free-text layoutRecommendations still parse.
  static List<String> _layout(Map<String, dynamic> j) {
    String placement(Object? e) => e is Map ? (e['placement']?.toString() ?? '').trim() : '';
    final buy = ((j['furnitureKeywords'] ?? []) as List).take(4);
    final placed = [
      for (final e in [...(j['keepItems'] ?? []) as List, ...buy])
        if (placement(e).isNotEmpty) placement(e)
    ];
    if (placed.isNotEmpty) return placed;
    return List<String>.from((j['layoutRecommendations'] ?? []).map((e) => e.toString()));
  }

  static double? _maxPrice(Object? v) =>
      v is num ? v.toDouble() : (v is String ? parsePrice(v) : null);
}

class LlmService {
  LlmService(this._auth);
  final AuthService _auth;

  Future<LlmDesignDraft> generateDesign({
    required String vlmAnalysis,
    required String userDescription,
    required double lengthM,
    required double widthM,
    required double heightM,
    required String style,
    required String roomType,
    int? budgetRm,
  }) async {
    final prompt = PromptBuilder.designPrompt(
      vlmAnalysis: vlmAnalysis,
      userDescription: userDescription,
      lengthM: lengthM,
      widthM: widthM,
      heightM: heightM,
      style: style,
      roomType: roomType,
      budgetRm: budgetRm,
    );

    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/ai/llm'),
      headers: _auth.authHeaders(),
      body: jsonEncode({
        'messages': [
          {'role': 'user', 'content': prompt},
        ],
      }),
    );

    // 503: the backend has no Anthropic key configured.
    if (res.statusCode == 503) {
      return _mockDraft(style: style, roomType: roomType);
    }
    if (res.statusCode != 200) {
      throw AuthException(apiErrorMessage(res,
          'LLM request failed (${res.statusCode}): ${res.body}'));
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final text = ((body['content'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((b) => b['type'] == 'text')
        .map((b) => b['text'].toString())
        .join('\n');
    if (text.trim().isEmpty) throw Exception('Empty LLM response.');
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
        isMock: true,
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