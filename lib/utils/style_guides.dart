/// How to get each Explore style's look, shown on its detail page: a palette,
/// key materials, signature pieces and one tip. Keyed by the names in
/// StyleCatalog.moodSuggestions (a test checks every Explore style has one).
class StyleGuide {
  const StyleGuide({
    required this.palette,
    required this.materials,
    required this.pieces,
    required this.tip,
  });

  final List<({String name, int hex})> palette;
  final List<String> materials;
  final List<String> pieces;
  final String tip;
}

const Map<String, StyleGuide> styleGuides = {
  // Calm & Airy
  'Scandinavian': StyleGuide(
    palette: [
      (name: 'White', hex: 0xFFF4F1EA), (name: 'Pale oak', hex: 0xFFD8C3A0),
      (name: 'Soft grey', hex: 0xFFB9B7B0), (name: 'Cobalt', hex: 0xFF1F5C8F),
      (name: 'Charcoal', hex: 0xFF3D3F42),
    ],
    materials: ['Light oak', 'Wool', 'Linen', 'Sheepskin', 'Matte ceramic'],
    pieces: ['Sheepskin-draped chair', 'Low white sideboard', 'Slim floor lamp', 'Herringbone oak floor'],
    tip: 'Keep walls and floors pale, warm them with wood and wool, and let one bold piece carry the colour.',
  ),
  'Minimalist': StyleGuide(
    palette: [
      (name: 'White', hex: 0xFFF5F4F0), (name: 'Warm grey', hex: 0xFFCFCAC2),
      (name: 'Stone', hex: 0xFFA59E94), (name: 'Walnut', hex: 0xFF4A3D33),
      (name: 'Black', hex: 0xFF222222),
    ],
    materials: ['Matte plaster', 'Dark wood', 'Concrete', 'Linen', 'Glass'],
    pieces: ['Low, clean-lined sofa', 'Handleless storage', 'One statement lamp', 'Low round coffee table'],
    tip: 'Give every object a home behind doors, and leave at least one surface completely bare.',
  ),
  'Japandi': StyleGuide(
    palette: [
      (name: 'Rice paper', hex: 0xFFEFE8DC), (name: 'Oak', hex: 0xFFC29B6C),
      (name: 'Clay', hex: 0xFFA8826A), (name: 'Moss', hex: 0xFF7D8467),
      (name: 'Charcoal', hex: 0xFF3A3633),
    ],
    materials: ['Oak', 'Bamboo', 'Paper', 'Linen', 'Stoneware'],
    pieces: ['Low platform bed or sofa', 'Woven pendant lights', 'Oak lattice room divider', 'Handmade ceramic pots'],
    tip: 'Keep furniture low to the ground and choose fewer, better pieces with visible craft.',
  ),
  'Coastal / Hamptons': StyleGuide(
    palette: [
      (name: 'White', hex: 0xFFF7F5F0), (name: 'Sand', hex: 0xFFE3D5BC),
      (name: 'Sky blue', hex: 0xFFA9C4D6), (name: 'Driftwood', hex: 0xFFA8987F),
      (name: 'Pebble grey', hex: 0xFF8C8A85),
    ],
    materials: ['Whitewashed wood', 'Weathered wood', 'Linen', 'Jute', 'Cotton'],
    pieces: ['Slipcovered white sofa', 'Weathered-wood coffee table', 'Louvred sideboard', 'Potted palms'],
    tip: 'Stick to white, sand and soft grey with a touch of sky blue, and keep fabrics loose and easy to wash.',
  ),
  // Warm & Cosy
  'Farmhouse': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFF1EADB), (name: 'Oatmeal', hex: 0xFFD9CBB3),
      (name: 'Sage', hex: 0xFF9AA58A), (name: 'Barn wood', hex: 0xFF8B6B4E),
      (name: 'Black iron', hex: 0xFF2A2724),
    ],
    materials: ['Reclaimed wood', 'Black iron', 'Shiplap', 'Cotton', 'Wool'],
    pieces: ['Exposed ceiling beams', 'Cast-iron wood stove', 'Woven patterned rug', 'Deep-set sash windows'],
    tip: 'Add one or two black iron accents per room so the wood and cream don\'t look flat.',
  ),
  'Rustic': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFE9DFCC), (name: 'Stone', hex: 0xFF9C9488),
      (name: 'Honey oak', hex: 0xFFB07A45), (name: 'Timber', hex: 0xFF7A5236),
      (name: 'Charcoal', hex: 0xFF2F302E),
    ],
    materials: ['Rough timber', 'Stone', 'Shearling', 'Woven seagrass', 'Wrought iron'],
    pieces: ['Stone fireplace', 'Stacked firewood by the hearth', 'Woven ottomans and baskets', 'Shearling armchairs'],
    tip: 'Let surfaces stay rough and imperfect: knots, scratches and patina are the point.',
  ),
  'Cottagecore': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFF3EBDD), (name: 'Butter', hex: 0xFFEFD9A0),
      (name: 'Rose', hex: 0xFFD9A5A0), (name: 'Sage', hex: 0xFFA3B18A),
      (name: 'Wood', hex: 0xFF9C7653),
    ],
    materials: ['Floral cotton', 'Turned wood', 'Lace', 'Wicker', 'Vintage china'],
    pieces: ['Floral skirted armchair', 'Lace-topped side table', 'Vintage china teapot', 'Trailing plants in hanging baskets'],
    tip: 'Mix two or three floral prints in different sizes, and add something handmade or vintage.',
  ),
  // Natural & Earthy
  'Organic Modern': StyleGuide(
    palette: [
      (name: 'Bone', hex: 0xFFEDE6DA), (name: 'Light oak', hex: 0xFFD0B48A),
      (name: 'Mushroom', hex: 0xFFB9A893), (name: 'Stone grey', hex: 0xFF8E8B85),
      (name: 'Olive', hex: 0xFF747A55),
    ],
    materials: ['Light oak', 'Bouclé', 'Linen', 'Rattan', 'Stoneware'],
    pieces: ['Curved bouclé armchair', 'Round coffee table', 'Rattan wall mirror', 'Indoor tree in a basket'],
    tip: 'Pick rounded shapes over sharp corners, and keep colour to earthy neutrals.',
  ),
  'Wabi-Sabi': StyleGuide(
    palette: [
      (name: 'Plaster', hex: 0xFFDCD3C4), (name: 'Ash', hex: 0xFF8F8A82),
      (name: 'Aged wood', hex: 0xFF89634B), (name: 'Moss', hex: 0xFF6F7358),
      (name: 'Charcoal', hex: 0xFF3B3835),
    ],
    materials: ['Limewash plaster', 'Aged wood', 'Raw clay', 'Linen', 'Stone'],
    pieces: ['Handmade clay pottery', 'Aged timber bench', 'Loose linen curtain', 'A dried branch in a vase'],
    tip: 'Choose handmade and worn over new and perfect, and leave empty space around each object.',
  ),
  'Tropical': StyleGuide(
    palette: [
      (name: 'Capiz white', hex: 0xFFEFE9DD), (name: 'Sand', hex: 0xFFD9C7A8),
      (name: 'Aqua', hex: 0xFF9EC4CC), (name: 'Palm', hex: 0xFF3F6B4A),
      (name: 'Dark timber', hex: 0xFF4A3426),
    ],
    materials: ['Teak', 'Polished concrete', 'Capiz shell', 'Linen', 'Stone'],
    pieces: ['Capiz-shell pendant lights', 'Dark teak daybed', 'Low sofa with aqua cushions', 'Big windows onto greenery'],
    tip: 'Balance dark timber with pale walls and plenty of greenery so it feels breezy, not heavy.',
  ),
  'Mediterranean': StyleGuide(
    palette: [
      (name: 'Whitewash', hex: 0xFFF4EFE6), (name: 'Sand', hex: 0xFFD8C3A0),
      (name: 'Terracotta', hex: 0xFFC0643F), (name: 'Olive', hex: 0xFF7E7A4A),
      (name: 'Sea blue', hex: 0xFF3E6E8E),
    ],
    materials: ['Rough plaster', 'Terracotta tile', 'Timber beams', 'Wrought iron', 'Linen'],
    pieces: ['Arched doorway or niche', 'Arched plaster fireplace', 'Timber-lined ceiling', 'Blue glass vase with branches'],
    tip: 'Keep walls white and textured, and use terracotta and wood for warmth underfoot and overhead.',
  ),
  // Moody & Bold
  'Industrial': StyleGuide(
    palette: [
      (name: 'Concrete', hex: 0xFFA3A19C), (name: 'Warm grey', hex: 0xFF6B6760),
      (name: 'Brick', hex: 0xFF9A4F38), (name: 'Weathered oak', hex: 0xFF9A8268),
      (name: 'Black steel', hex: 0xFF262626),
    ],
    materials: ['Exposed brick', 'Black steel', 'Concrete', 'Leather', 'Reclaimed wood'],
    pieces: ['Black leather sofa', 'Metal spiral staircase', 'Metal dome pendant', 'Reclaimed-wood dining table'],
    tip: 'Soften the hard materials with leather, wood and a big rug so it feels lived in, not cold.',
  ),
  'Dark Academia': StyleGuide(
    palette: [
      (name: 'Parchment', hex: 0xFFE6D9BE), (name: 'Brass', hex: 0xFFB08D57),
      (name: 'Oxblood', hex: 0xFF5E2128), (name: 'Forest', hex: 0xFF2F4A3A),
      (name: 'Walnut', hex: 0xFF4E3424),
    ],
    materials: ['Dark wood', 'Leather', 'Tapestry', 'Worn floorboards', 'Brass'],
    pieces: ['Floor-to-ceiling bookshelves', 'Dark wood-panelled walls', 'Tapestry or mural wall', 'Tall panelled doors'],
    tip: 'Go dark on the walls with wood panelling or deep paint, and layer warm lamps at different heights instead of one ceiling light.',
  ),
  'Art Deco': StyleGuide(
    palette: [
      (name: 'Ivory', hex: 0xFFEFE6D2), (name: 'Gold', hex: 0xFFC9A44C),
      (name: 'Emerald', hex: 0xFF1F5B4A), (name: 'Mahogany', hex: 0xFF5A2E22),
      (name: 'Black', hex: 0xFF1A1A1A),
    ],
    materials: ['Wood veneer', 'Brass', 'Velvet', 'Marble', 'Glass'],
    pieces: ['Curved velvet sofa', 'Fan-motif wall panels', 'Black-and-white checkerboard floor', 'Tiered crystal chandelier'],
    tip: 'Repeat one geometric motif, like fans, chevrons or arches, across fabrics, lights and mirrors.',
  ),
  // Bright & Playful
  'Bohemian (Boho)': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFEFE4D0), (name: 'Mustard', hex: 0xFFD2A13A),
      (name: 'Terracotta', hex: 0xFFB5603E), (name: 'Teal', hex: 0xFF2F6B6B),
      (name: 'Oxblood', hex: 0xFF5A2A2E),
    ],
    materials: ['Woven seagrass', 'Chunky knit', 'Leather', 'Jute', 'Terracotta pots'],
    pieces: ['Vintage leather armchair', 'Chunky knit pouf', 'Plants in woven baskets', 'Trailing plants on shelves'],
    tip: 'Layer rugs and textiles in warm tones, and add plants at every height.',
  ),
  'Mid-Century Modern': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFEFE6D3), (name: 'Mustard', hex: 0xFFD4A02F),
      (name: 'Orange', hex: 0xFFD2693A), (name: 'Olive', hex: 0xFF6F7440),
      (name: 'Teak', hex: 0xFF9A5B2E),
    ],
    materials: ['Teak', 'Walnut', 'Moulded plywood', 'Wool', 'Brass'],
    pieces: ['Arc floor lamp', 'Olive sofa on tapered legs', 'Slatted walnut coffee table', 'Wood-frame lounge chairs'],
    tip: 'Keep furniture slim and raised on legs, and use the bright colours as accents against warm wood.',
  ),
  'Maximalist': StyleGuide(
    palette: [
      (name: 'Marigold', hex: 0xFFE9A23B), (name: 'Fuchsia', hex: 0xFFD9457A),
      (name: 'Emerald', hex: 0xFF3E7B4A), (name: 'Teal', hex: 0xFF1F6E6A),
      (name: 'Navy', hex: 0xFF1B2A4A),
    ],
    materials: ['Velvet', 'Brass', 'Printed textiles', 'Copper', 'Faux fur'],
    pieces: ['Gallery wall of mixed art', 'Jewel-tone velvet sofa', 'Clashing patterned cushions', 'Plants and collected objects'],
    tip: 'Repeat one colour in at least three places so the mix looks planned, not chaotic.',
  ),
  // Luxe & Polished
  'Quiet Luxury': StyleGuide(
    palette: [
      (name: 'Ivory', hex: 0xFFF3EEE4), (name: 'Oatmeal', hex: 0xFFE3D8C6),
      (name: 'Camel', hex: 0xFFB08A5E), (name: 'Taupe', hex: 0xFF8E8174),
      (name: 'Espresso', hex: 0xFF3B2E26),
    ],
    materials: ['Marble', 'Walnut', 'Cashmere', 'Bouclé', 'Brushed bronze'],
    pieces: ['Deep, tailored sofa', 'Walnut-panelled wall', 'Cashmere throw', 'Sculptural wall art'],
    tip: 'Spend on fewer, better materials and keep the palette tonal: no logos, no shine.',
  ),
  'Neoclassical': StyleGuide(
    palette: [
      (name: 'Ivory', hex: 0xFFF1EBDF), (name: 'Marble', hex: 0xFFE6E2DA),
      (name: 'Gilt', hex: 0xFFB8964F), (name: 'Cognac', hex: 0xFF7A4024),
      (name: 'Black marble', hex: 0xFF2A2622),
    ],
    materials: ['Marble', 'Plaster mouldings', 'Travertine', 'Crystal', 'Linen'],
    pieces: ['Marble fireplace', 'Classical bust or urn', 'Panelled walls', 'Crystal wall sconce'],
    tip: 'Arrange things in pairs around a centre point. Symmetry is what makes it look classical.',
  ),
  'Modern Glam': StyleGuide(
    palette: [
      (name: 'Marble', hex: 0xFFEDEBE7), (name: 'Ice blue', hex: 0xFFB9CED8),
      (name: 'Silver', hex: 0xFFB4B7BC), (name: 'Dove grey', hex: 0xFF8E8D8B),
      (name: 'Black marble', hex: 0xFF242426),
    ],
    materials: ['Velvet', 'Mirrored glass', 'Marble', 'Polished chrome', 'Plush wool'],
    pieces: ['Tufted velvet sofa', 'Glass and chrome coffee table', 'Black marble feature wall', 'Grey wingback armchair'],
    tip: 'Keep shapes clean and modern so the shine and velvet look polished, not over the top.',
  ),
};
