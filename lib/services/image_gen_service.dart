import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

/// Generates a photoreal room render from the finalized design brief using
/// OpenAI's image model. Returns the raw PNG bytes, or `null` when generation
/// is unavailable (no key) or fails — callers fall back to the placeholder.
class ImageGenService {
  Future<Uint8List?> generateRoomImage({
    required String style,
    required String roomType,
    required String description,
    List<String> paletteNames = const [],
  }) async {
    final apiKey = AppConstants.openAiApiKey;
    if (apiKey.isEmpty) return null;

    final palette =
        paletteNames.isEmpty ? '' : ' Colour palette: ${paletteNames.join(', ')}.';
    final brief =
        description.trim().isEmpty ? '' : ' Brief: ${description.trim()}.';
    final prompt =
        'Photorealistic interior design render of a $style $roomType, '
        'professionally staged, natural daylight, wide-angle, magazine quality.'
        '$palette$brief';

    try {
      final res = await http.post(
        Uri.parse('https://api.openai.com/v1/images/generations'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode({
          'model': AppConstants.imageModel,
          'prompt': prompt,
          'size': '1024x1024',
          'n': 1,
        }),
      );
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final data = (body['data'] as List?) ?? const [];
      if (data.isEmpty) return null;
      final b64 = (data.first as Map<String, dynamic>)['b64_json']?.toString();
      if (b64 == null || b64.isEmpty) return null;
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }
}
