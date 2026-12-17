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
    // Permanent parts change only when the user's own brief asks for it.
    final unlessAsked = description.trim().isEmpty
        ? ''
        : ', unless the brief explicitly asks to change one: then change only that part, exactly as asked';
    final room = roomPhoto == null
        ? ''
        : " The first image is the client's room. Edit this room; do not "
            'build a new one. Keep the camera angle and framing exactly, and '
            'remove any watermarks or text. Every permanent part of the '
            'building stays exactly as in the photo, with the same number, '
            'position, size, shape and colour: walls and their colour, floor '
            'and its material, ceiling and ceiling lights, windows, window '
            'frames and grilles, doors and door frames, built-in wardrobes and '
            'cabinets, aircon unit, ceiling fan, sockets, switches, pipes, '
            'beams and pillars. Never add, move, resize or remove any of them, '
            'or hide them behind furniture, and keep the view through the windows$unlessAsked. '
            '${keep.isEmpty ? 'Remove everything in it that is not part of the building' : 'Keep these existing pieces from it, with the same shape and size: ${keep.join(', ')}. Restyle them to the $style style with new bedding, cushions, throws and curtains, so the room clearly looks redesigned. Remove everything else in it that is not part of the building'}: '
            'all furniture, rugs, curtains, lamps, loose appliances (TV, '
            'fridge, standing fan), boxes, bags, clothes, papers and clutter. '
            'The colour palette is for the furniture, textiles and decor only'
            '${description.trim().isEmpty ? '' : ', unless the brief asks for new wall or floor colours'}.';
    // The render shows the shopping list, no more and no less: a piece with no
    // IKEA photo (search link) is still named, and the layout text may not add others.
    final noPhoto = products.where((p) => !refs.contains(p)).map((p) => p.name).toList();
    final only = ' The room shows only these pieces'
        '${keep.isEmpty ? '' : ' and the kept pieces'}, plus small decor '
        '(plants, cushions, art); no other furniture or lamps (floor, table or '
        'pendant), even if the layout below names them.';
    final items = refs.isNotEmpty
        ? ' Furnish it with the exact products shown in the '
            '${roomPhoto == null ? '' : 'other '}reference images, matching '
            'their shape, colour and material: '
            '${refs.map((p) => p.name).join(', ')}.'
            '${noPhoto.isEmpty ? '' : ' Also add: ${noPhoto.join(', ')}.'}$only'
        : products.isNotEmpty
            ? ' Furnish it with: ${noPhoto.join(', ')}.$only'
            : furniture.isEmpty
                ? ''
                : ' Furnish it with: ${furniture.join(', ')}.$only';
    final palette =
        paletteNames.isEmpty ? '' : ' Colour palette: ${paletteNames.join(', ')}.';
    final plan = layout.isEmpty ? '' : ' Layout: ${layout.join(' ')}';
    final brief =
        description.trim().isEmpty ? '' : ' Brief: ${description.trim()}.';
    final prompt =
        'Photorealistic interior design render of a fully furnished, '
        'professionally styled $style $roomType, natural daylight, '
        // A wider view than the photo makes the model invent walls and windows.
        '${roomPhoto == null ? 'wide-angle, ' : ''}'
        'magazine quality, no text or watermarks. The room is '
        '${lengthM.toStringAsFixed(1)}m x ${widthM.toStringAsFixed(1)}m with a '
        '${heightM.toStringAsFixed(1)}m ceiling; every piece must be a '
        'realistic size for a room this big. Arrange it so it is '
        'usable: no furniture blocks a door, window, or the doors and drawers '
        'of a wardrobe or cabinet; leave clear floor in front of them and a '
        'walkway through the room. No piece stands in front of any part of a '
        'window, including its lower half: a sofa, bench, bed, shelf or cabinet '
        'goes against solid wall only. Every socket and switch stays visible, '
        'with no furniture in front of it. Put each piece where the layout '
        'below says. A bed has its headboard against a solid '
        'wall, not across a window and not directly facing the door. Do not '
        'add, move or remove any window, window grille, door, aircon unit, '
        'ceiling fan, socket or switch$unlessAsked. This is a home in Malaysia, hot and '
        'humid, cooled by aircon and fans: whatever the style, never add a '
        'fireplace, radiator, space heater, firewood or wall-to-wall carpet.'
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
              'Edit the first image: replace the ${oldPiece.name} with the product in the second image, matching its shape, colour and material, at a realistic size in the same place. Keep everything else exactly the same: walls, floor, ceiling, windows, window grilles, doors, aircon unit, ceiling fan, other furniture, decor, lighting and camera angle. No text or watermarks.',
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
