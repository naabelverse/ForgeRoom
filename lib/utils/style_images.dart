// Single source of truth for a style name → its curated photo.
//
// The Unsplash URL scheme and the style-name → photo-id map were lifted
// out of the original Explore catalogue so the Explore screen and the "Browse all styles" picker show
// the same image for a given style. Edit the catalogue's photos here, in one
// place; Explore reads back through [styleImageUrl] / [forgeImageUrl].

/// Shared Unsplash photo URL fragments. Each entry below stores only the photo
/// id between these two — keeps the map readable and the scheme in one spot.
const _img = 'https://images.unsplash.com/photo-';

/// Builds a full Unsplash photo URL from a bare [id] using the shared scheme.
/// [width] is the pixel width Unsplash serves: small for thumbnails.
String forgeImageUrl(String id, {int width = 1200}) => '$_img$id?fm=jpg&q=85&w=$width&auto=format&fit=crop';

/// Style name → Unsplash photo id. Keys are exactly StyleCatalog.all (the
/// Explore styles plus 'Modern'); each photo was checked by eye to show its
/// style, at the cards' wide crop too.
const Map<String, String> _styleImageIds = {
  'Minimalist': '1724582586529-62622e50c0b3',
  'Scandinavian': '1493809842364-78817add7ffb',
  'Industrial': '1505873242700-f289a29e1e0f',
  'Tropical': '1668277157922-ecd8330ea809',
  'Modern': '1586023492125-27b2c045efd7',
  'Japandi': '1772797583328-f83bc3f94f80',
  'Coastal / Hamptons': '1762529716272-b316f61502e7',
  'Farmhouse': '1782346020917-388d9934045f',
  'Rustic': '1696860740767-f4211c9209f4',
  'Cottagecore': '1731060458043-14bad97ef745',
  'Organic Modern': '1631510390389-c1e4fb20ff31',
  'Wabi-Sabi': '1677204707224-472d63fe2a66',
  'Mediterranean': '1788398882568-62c336043c72',
  'Dark Academia': '1640273837947-ea830d50c191',
  // AI-generated (Canva): free stock had no moody, home-style Deco room.
  // Served from web/styles/ by the web deploy, so a full URL, not an id.
  'Art Deco': 'https://forgeroom.naabel.com/styles/art-deco.jpg',
  'Bohemian (Boho)': '1622763853951-ded5a33cb724',
  'Mid-Century Modern': '1634954156587-45fcb6564120',
  'Maximalist': '1650138318699-a7916aced967',
  'Quiet Luxury': '1757924461488-ef9ad0670978',
  'Neoclassical': '1782392399192-0828e79a941b',
  'Modern Glam': '1592401526914-7e5d94a8d6fa',
};

/// The curated photo URL for [styleName], or null when the style has no image
/// (caller should fall back to a neutral placeholder).
String? styleImageUrl(String styleName, {int width = 1200}) {
  final id = _styleImageIds[styleName];
  if (id == null) return null;
  return id.startsWith('https://') ? id : forgeImageUrl(id, width: width);
}
