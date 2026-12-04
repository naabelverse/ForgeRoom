import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/furniture_product.dart';
import '../utils/constants.dart';
import 'auth_service.dart';

/// Generates a photoreal room render from the finalized design brief using
/// OpenAI's image model. Returns the raw PNG bytes, or `null` when generation
/// is unavailable (no key on the backend) or fails — callers fall back to the placeholder.
class ImageGenService {
  ImageGenService(this._auth);
  final AuthService _auth;

  /// With [roomPhoto] and/or real IKEA [products], the backend edits the
  /// user's own photo using the product photos as references, so the render
  /// shows their room with the suggested products rather than a stock interior.
  Future<Uint8List?> generateRoomImage({
    required String style,
    required String roomType,
    required String description,
    required double lengthM,
    required double widthM,
    required double heightM,
    Uint8List? roomPhoto,
    List<String> paletteNames = const [],
    List<String> furniture = const [],
    List<FurnitureProduct> products = const [],
    List<String> layout = const [],
    List<String> keep = const [],
  }) async {
    // Sample (mock) products have no real photo; the backend only accepts IKEA URLs.
    final refs = products
        .where((p) => p.imageUrl?.startsWith('https://www.ikea.com/') ?? false)
        .take(4)
        .toList();
    final room = roomPhoto == null
        ? ''
        : " The first image is the client's room: keep its walls, doors, "
            'windows, floor and camera angle exactly, and remove any watermarks or text. '
            '${keep.isEmpty ? 'Remove everything in it that is not part of the building' : 'Keep these existing pieces from it, with the same shape and size: ${keep.join(', ')}. Restyle them to the $style style with new bedding, cushions, throws and curtains, so the room clearly looks redesigned. Remove everything else in it that is not part of the building'}: '
            'all furniture, rugs, curtains, lamps, appliances, boxes, bags, '
            'clothes, papers and clutter. Only the walls, floor, ceiling, '
            'windows, doors and built-in fixtures stay.';
    final items = refs.isNotEmpty
        ? ' Furnish it with the exact products shown in the '
            '${roomPhoto == null ? '' : 'other '}reference images, matching '
            'their shape, colour and material: '
            '${refs.map((p) => p.name).join(', ')}. Add only small decor '
            '(plants, cushions, art) beyond these, no other new large furniture.'
        : furniture.isEmpty
            ? ''
            : ' Furnish it with: ${furniture.join(', ')}.';
    final palette =
        paletteNames.isEmpty ? '' : ' Colour palette: ${paletteNames.join(', ')}.';
    final plan = layout.isEmpty ? '' : ' Layout: ${layout.join(' ')}';
    final brief =
        description.trim().isEmpty ? '' : ' Brief: ${description.trim()}.';
    final prompt =
        'Photorealistic interior design render of a fully furnished, '
        'professionally styled $style $roomType, natural daylight, wide-angle, '
        'magazine quality, no text or watermarks. The room is '
        '${lengthM.toStringAsFixed(1)}m x ${widthM.toStringAsFixed(1)}m with a '
        '${heightM.toStringAsFixed(1)}m ceiling; every piece must be a '
        'realistic size for a room this big. Arrange it so it is '
        'usable: no furniture blocks a door, window, or the doors and drawers '
        'of a wardrobe or cabinet; leave clear floor in front of them and a '
        'walkway through the room. A bed has its headboard against a solid '
        'wall, not across a window and not directly facing the door. Do not '
        'add, move or remove any window, door, aircon unit, ceiling fan, '
        'socket or switch.'
        '$room$items$palette$plan$brief';

    try {
      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/ai/image'),
        headers: _auth.authHeaders(),
        body: jsonEncode({
          'prompt': prompt,
          if (roomPhoto != null) 'image': base64Encode(roomPhoto),
          if (refs.isNotEmpty) 'refs': refs.map((p) => p.imageUrl).toList(),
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

  /// Edits an existing [render] so [newPiece] replaces [oldPiece]. Null on failure.
  Future<Uint8List?> swapInRender({
    required Uint8List render,
    required FurnitureProduct oldPiece,
    required FurnitureProduct newPiece,
  }) async {
    final ref = newPiece.imageUrl;
    try {
      final res = await http.post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/ai/image'),
        headers: _auth.authHeaders(),
        body: jsonEncode({
          'prompt':
              'Edit the first image: replace the ${oldPiece.name} with the product in the second image, matching its shape, colour and material, at a realistic size in the same place. Keep everything else exactly the same: walls, floor, windows, other furniture, decor, lighting and camera angle. No text or watermarks.',
          'image': base64Encode(render),
          if (ref != null && ref.startsWith('https://www.ikea.com/')) 'refs': [ref],
        }),
      );
      if (res.statusCode != 200) return null;
      final data = (jsonDecode(res.body)['data'] as List?) ?? const [];
      if (data.isEmpty) return null;
      final b64 = (data.first as Map<String, dynamic>)['b64_json']?.toString();
      if (b64 == null || b64.isEmpty) return null;
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }
}
