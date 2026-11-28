import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import 'auth_service.dart';

/// Generates a photoreal room render from the finalized design brief using
/// OpenAI's image model. Returns the raw PNG bytes, or `null` when generation
/// is unavailable (no key on the backend) or fails — callers fall back to the placeholder.
class ImageGenService {
  ImageGenService(this._auth);
  final AuthService _auth;

  Future<Uint8List?> generateRoomImage({
    required String style,
    required String roomType,
    required String description,
    String? roomAnalysis,
    List<String> paletteNames = const [],
    List<String> furniture = const [],
    List<String> layout = const [],
  }) async {
    final palette =
        paletteNames.isEmpty ? '' : ' Colour palette: ${paletteNames.join(', ')}.';
    final brief =
        description.trim().isEmpty ? '' : ' Brief: ${description.trim()}.';
    final items =
        furniture.isEmpty ? '' : ' Furnish it with: ${furniture.join(', ')}.';
    final plan = layout.isEmpty ? '' : ' Layout: ${layout.take(3).join(' ')}';
    // Only the shell (windows, doors, surfaces) from the photo survey: the full
    // survey says "room is empty" and mentions watermarks, which the image
    // model copies literally instead of furnishing the room.
    final shell = (roomAnalysis ?? '')
        .split('\n')
        .where((l) =>
            l.startsWith('Fixed features:') || l.startsWith('Surfaces:'))
        .join(' ');
    final room = shell.isEmpty
        ? ''
        : ' Keep the same room shell and camera angle: $shell';
    final prompt =
        'Photorealistic interior design render of a fully furnished, '
        'professionally styled $style $roomType, natural daylight, wide-angle, '
        'magazine quality, no text or watermarks.'
        '$palette$items$plan$brief$room';

    try {
      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/ai/image'),
        headers: _auth.authHeaders(),
        body: jsonEncode({'prompt': prompt}),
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
