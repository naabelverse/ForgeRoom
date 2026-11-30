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
      (name: 'Soft grey', hex: 0xFFB9B7B0), (name: 'Sage', hex: 0xFF9CAF94),
      (name: 'Charcoal', hex: 0xFF3D3F42),
    ],
    materials: ['Light oak', 'Wool', 'Linen', 'Sheepskin', 'Matte ceramic'],
    pieces: ['Light-wood dining chairs', 'Chunky wool throw', 'Simple pendant lamp', 'Low oak sideboard'],
    tip: 'Keep walls and floors pale, and bring warmth in through wood and textiles rather than colour.',
  ),
  'Minimalist': StyleGuide(
    palette: [
      (name: 'White', hex: 0xFFF5F4F0), (name: 'Warm grey', hex: 0xFFCFCAC2),
      (name: 'Stone', hex: 0xFFA59E94), (name: 'Oak', hex: 0xFFC4A57D),
      (name: 'Black', hex: 0xFF222222),
    ],
    materials: ['Matte plaster', 'Pale oak', 'Concrete', 'Linen', 'Glass'],
    pieces: ['Low, clean-lined sofa', 'Handleless storage', 'One statement lamp', 'A single large artwork'],
    tip: 'Give every object a home behind doors, and leave at least one surface completely bare.',
  ),
  'Japandi': StyleGuide(
    palette: [
      (name: 'Rice paper', hex: 0xFFEFE8DC), (name: 'Oak', hex: 0xFFC29B6C),
      (name: 'Clay', hex: 0xFFA8826A), (name: 'Moss', hex: 0xFF7D8467),
      (name: 'Charcoal', hex: 0xFF3A3633),
    ],
    materials: ['Oak', 'Bamboo', 'Paper', 'Linen', 'Stoneware'],
    pieces: ['Low platform bed or sofa', 'Paper lantern pendant', 'Slatted wood screen', 'Handmade ceramic vase'],
    tip: 'Keep furniture low to the ground and choose fewer, better pieces with visible craft.',
  ),
  'Coastal / Hamptons': StyleGuide(
    palette: [
      (name: 'White', hex: 0xFFF7F5F0), (name: 'Sand', hex: 0xFFE3D5BC),
      (name: 'Sky blue', hex: 0xFFA9C4D6), (name: 'Driftwood', hex: 0xFFA8987F),
      (name: 'Navy', hex: 0xFF24395A),
    ],
    materials: ['Whitewashed wood', 'Linen', 'Rattan', 'Jute', 'Cotton'],
    pieces: ['Slipcovered white sofa', 'Rattan armchair', 'Jute rug', 'Striped cushions'],
    tip: 'Stick to white, sand and blue, and keep fabrics loose and easy to wash.',
  ),
  // Warm & Cosy
  'Farmhouse': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFF1EADB), (name: 'Oatmeal', hex: 0xFFD9CBB3),
      (name: 'Sage', hex: 0xFF9AA58A), (name: 'Barn wood', hex: 0xFF8B6B4E),
      (name: 'Black iron', hex: 0xFF2A2724),
    ],
    materials: ['Reclaimed wood', 'Black iron', 'Shiplap', 'Cotton', 'Galvanised metal'],
    pieces: ['Farmhouse table with benches', 'Exposed ceiling beams', 'Cast-iron wood stove', 'Open shelves with crockery'],
    tip: 'Add one or two black iron accents per room so the wood and cream don\'t look flat.',
  ),
  'Rustic': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFE9DFCC), (name: 'Stone', hex: 0xFF9C9488),
      (name: 'Rust', hex: 0xFFA0522D), (name: 'Moss', hex: 0xFF5F6B45),
      (name: 'Timber', hex: 0xFF7A5236),
    ],
    materials: ['Rough timber', 'Stone', 'Leather', 'Wool', 'Wrought iron'],
    pieces: ['Stone fireplace', 'Live-edge wood table', 'Leather armchair', 'Plaid wool throw'],
    tip: 'Let surfaces stay rough and imperfect: knots, scratches and patina are the point.',
  ),
  'Cottagecore': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFF3EBDD), (name: 'Butter', hex: 0xFFEFD9A0),
      (name: 'Rose', hex: 0xFFD9A5A0), (name: 'Sage', hex: 0xFFA3B18A),
      (name: 'Wood', hex: 0xFF9C7653),
    ],
    materials: ['Floral cotton', 'Painted wood', 'Lace', 'Wicker', 'Vintage china'],
    pieces: ['Floral armchair', 'Painted dresser with china', 'Wicker baskets', 'Fresh flowers in jugs'],
    tip: 'Mix two or three floral prints in different sizes, and add something handmade or vintage.',
  ),
  // Natural & Earthy
  'Organic Modern': StyleGuide(
    palette: [
      (name: 'Bone', hex: 0xFFEDE6DA), (name: 'Mushroom', hex: 0xFFB9A893),
      (name: 'Terracotta', hex: 0xFFB86F4E), (name: 'Olive', hex: 0xFF747A55),
      (name: 'Walnut', hex: 0xFF5C4331),
    ],
    materials: ['Travertine', 'Bouclé', 'Light wood', 'Linen', 'Rattan'],
    pieces: ['Curved bouclé sofa', 'Round travertine coffee table', 'Sculptural floor lamp', 'Large leafy plant'],
    tip: 'Pick rounded shapes over sharp corners, and keep colour to earthy neutrals.',
  ),
  'Wabi-Sabi': StyleGuide(
    palette: [
      (name: 'Plaster', hex: 0xFFDCD3C4), (name: 'Clay', hex: 0xFFB9A38A),
      (name: 'Ash', hex: 0xFF8F8A82), (name: 'Moss', hex: 0xFF6F7358),
      (name: 'Charcoal', hex: 0xFF3B3835),
    ],
    materials: ['Limewash plaster', 'Aged wood', 'Raw clay', 'Linen', 'Stone'],
    pieces: ['Handmade clay pottery', 'Aged timber bench', 'Rumpled linen bedding', 'A dried branch in a vase'],
    tip: 'Choose handmade and worn over new and perfect, and leave empty space around each object.',
  ),
  'Tropical': StyleGuide(
    palette: [
      (name: 'Capiz white', hex: 0xFFEFE9DD), (name: 'Sand', hex: 0xFFD9C7A8),
      (name: 'Rattan', hex: 0xFFB88A55), (name: 'Palm', hex: 0xFF3F6B4A),
      (name: 'Dark timber', hex: 0xFF4A3426),
    ],
    materials: ['Teak', 'Rattan', 'Capiz shell', 'Linen', 'Stone'],
    pieces: ['Capiz-shell pendant light', 'Dark teak daybed', 'Rattan armchair', 'Large palm or monstera'],
    tip: 'Balance dark timber with pale walls and plenty of greenery so it feels breezy, not heavy.',
  ),
  'Mediterranean': StyleGuide(
    palette: [
      (name: 'Whitewash', hex: 0xFFF4EFE6), (name: 'Sand', hex: 0xFFD8C3A0),
      (name: 'Terracotta', hex: 0xFFC0643F), (name: 'Olive', hex: 0xFF7E7A4A),
      (name: 'Sea blue', hex: 0xFF3E6E8E),
    ],
    materials: ['Rough plaster', 'Terracotta tile', 'Timber beams', 'Wrought iron', 'Linen'],
    pieces: ['Arched doorway or niche', 'Terracotta floor tiles', 'Wrought-iron lantern', 'Olive tree in a pot'],
    tip: 'Keep walls white and textured, and use terracotta and wood for warmth underfoot and overhead.',
  ),
  // Moody & Bold
  'Industrial': StyleGuide(
    palette: [
      (name: 'Concrete', hex: 0xFFA3A19C), (name: 'Warm grey', hex: 0xFF6B6760),
      (name: 'Brick', hex: 0xFF9A4F38), (name: 'Tan leather', hex: 0xFF8C5A35),
      (name: 'Black steel', hex: 0xFF262626),
    ],
    materials: ['Exposed brick', 'Black steel', 'Concrete', 'Leather', 'Reclaimed wood'],
    pieces: ['Leather club chair', 'Metal-frame shelving', 'Exposed-bulb pendants', 'Reclaimed-wood table'],
    tip: 'Soften the hard materials with leather, wood and a big rug so it feels lived in, not cold.',
  ),
  'Dark Academia': StyleGuide(
    palette: [
      (name: 'Parchment', hex: 0xFFE6D9BE), (name: 'Brass', hex: 0xFFB08D57),
      (name: 'Oxblood', hex: 0xFF5E2128), (name: 'Forest', hex: 0xFF2F4A3A),
      (name: 'Walnut', hex: 0xFF4E3424),
    ],
    materials: ['Dark wood', 'Leather', 'Brass', 'Velvet', 'Tweed'],
    pieces: ['Floor-to-ceiling bookshelves', 'Leather wingback chair', 'Brass desk lamp', 'Oil paintings in gilt frames'],
    tip: 'Paint the walls a deep colour and layer warm lamps at different heights instead of one ceiling light.',
  ),
  'Art Deco': StyleGuide(
    palette: [
      (name: 'Ivory', hex: 0xFFEFE6D2), (name: 'Gold', hex: 0xFFC9A44C),
      (name: 'Emerald', hex: 0xFF1F5B4A), (name: 'Sapphire', hex: 0xFF24406E),
      (name: 'Black', hex: 0xFF1A1A1A),
    ],
    materials: ['Lacquer', 'Brass', 'Velvet', 'Marble', 'Mirrored glass'],
    pieces: ['Curved velvet sofa', 'Sunburst mirror', 'Black-and-white checkerboard floor', 'Fan-shaped wall lights'],
    tip: 'Repeat one geometric motif, like fans, chevrons or arches, across fabrics, lights and mirrors.',
  ),
  // Bright & Playful
  'Bohemian (Boho)': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFEFE4D0), (name: 'Mustard', hex: 0xFFD2A13A),
      (name: 'Terracotta', hex: 0xFFB5603E), (name: 'Teal', hex: 0xFF2F6B6B),
      (name: 'Plum', hex: 0xFF6B3A4E),
    ],
    materials: ['Rattan', 'Macramé', 'Kilim rugs', 'Linen', 'Carved wood'],
    pieces: ['Layered kilim rugs', 'Rattan hanging chair', 'Floor cushions and poufs', 'Trailing plants'],
    tip: 'Layer rugs and textiles in warm tones, and add plants at every height.',
  ),
  'Mid-Century Modern': StyleGuide(
    palette: [
      (name: 'Cream', hex: 0xFFEFE6D3), (name: 'Mustard', hex: 0xFFD4A02F),
      (name: 'Orange', hex: 0xFFD2693A), (name: 'Olive', hex: 0xFF6F7440),
      (name: 'Teak', hex: 0xFF9A5B2E),
    ],
    materials: ['Teak', 'Walnut', 'Moulded plywood', 'Wool', 'Brass'],
    pieces: ['Tapered-leg teak sideboard', 'Arc floor lamp', 'Lounge chair with ottoman', 'Sunburst wall clock'],
    tip: 'Keep furniture slim and raised on legs, and use the bright colours as accents against warm wood.',
  ),
  'Maximalist': StyleGuide(
    palette: [
      (name: 'Marigold', hex: 0xFFE9A23B), (name: 'Fuchsia', hex: 0xFFD9457A),
      (name: 'Emerald', hex: 0xFF3E7B4A), (name: 'Teal', hex: 0xFF1F6E6A),
      (name: 'Navy', hex: 0xFF1B2A4A),
    ],
    materials: ['Velvet', 'Brass', 'Printed textiles', 'Lacquered wood', 'Patterned rugs'],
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
    materials: ['Cashmere', 'Travertine', 'Walnut', 'Bouclé', 'Brushed bronze'],
    pieces: ['Deep, tailored sofa', 'Travertine side table', 'Cashmere throw', 'Large abstract artwork'],
    tip: 'Spend on fewer, better materials and keep the palette tonal: no logos, no shine.',
  ),
  'Neoclassical': StyleGuide(
    palette: [
      (name: 'Ivory', hex: 0xFFF1EBDF), (name: 'Marble', hex: 0xFFE6E2DA),
      (name: 'Dove grey', hex: 0xFFBDB8AE), (name: 'Sage', hex: 0xFF9AA38F),
      (name: 'Gilt', hex: 0xFFB8964F),
    ],
    materials: ['Marble', 'Plaster mouldings', 'Painted wood', 'Silk', 'Gilt'],
    pieces: ['Marble fireplace', 'Classical bust or urn', 'Panelled walls', 'A pair of matching armchairs'],
    tip: 'Arrange things in pairs around a centre point. Symmetry is what makes it look classical.',
  ),
  'Modern Glam': StyleGuide(
    palette: [
      (name: 'Marble', hex: 0xFFEDEBE7), (name: 'Ice blue', hex: 0xFFB9CED8),
      (name: 'Silver', hex: 0xFFB4B7BC), (name: 'Dove grey', hex: 0xFF8E8D8B),
      (name: 'Black marble', hex: 0xFF242426),
    ],
    materials: ['Velvet', 'Mirrored glass', 'Marble', 'Polished chrome', 'Glass'],
    pieces: ['Tufted velvet sofa', 'Glass and chrome coffee table', 'Black marble feature wall', 'Crystal chandelier'],
    tip: 'Keep shapes clean and modern so the shine and velvet look polished, not over the top.',
  ),
};
