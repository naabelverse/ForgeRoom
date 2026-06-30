// Single source of truth for a style name → its curated photo.
//
// The Unsplash URL scheme and the style-name → photo-id map were lifted
// verbatim out of the Explore catalogue (`lib/screens/explore_screen.dart`
// `_categories`) so the Explore screen and the "Browse all styles" picker show
// the same image for a given style. Edit the catalogue's photos here, in one
// place; Explore reads back through [styleImageUrl] / [forgeImageUrl].

/// Shared Unsplash photo URL fragments. Each entry below stores only the photo
/// id between these two — keeps the map readable and the scheme in one spot.
const _img = 'https://images.unsplash.com/photo-';
const _imgQ = '?fm=jpg&q=85&w=1200&auto=format&fit=crop';

/// Builds a full Unsplash photo URL from a bare [id] using the shared scheme.
/// Used for entries that aren't keyed by style name (the Explore moods rail and
/// the featured card's distinct hero photo).
String forgeImageUrl(String id) => '$_img$id$_imgQ';

/// Style name → Unsplash photo id. Keys mirror the Explore Styles catalogue
/// names exactly (see `explore_screen.dart` `_categories`), plus the one
/// StyleCatalog preset ('Tropical') that has no catalogue entry of its own.
const Map<String, String> _styleImageIds = {
  // Minimalist & Scandinavian
  'Minimalist': '1605774337664-7a846e9cdf17',
  'Scandinavian': '1493809842364-78817add7ffb',
  'Japandi': '1772797583328-f83bc3f94f80',
  'Warm Minimalist': '1631679706909-1844bbd07221',
  'Wabi-Sabi': '1677204707224-472d63fe2a66',
  'Organic Modern': '1583847268964-b28dc8f51f92',
  // Modern & Contemporary
  'Modern': '1586023492125-27b2c045efd7',
  'Contemporary': '1729086046027-09979ade13fd',
  'Mid-Century Modern': '1540518614846-7eded433c457',
  'Urban Modern': '1522708323590-d24dbb6b0267',
  'Luxe Modern': '1780257563050-0ee78acfeee8',
  'High-Tech': '1758369637013-352ed7636c33',
  'Retrofuturism': '1725042893312-5ec0dea9e369',
  'Industrial': '1773069459487-3d2d7bb4532e',
  'Industrial Chic': '1759264244827-1dde5bee00a5',
  // Glamorous & Luxe
  'Modern Glam': '1631510083755-11ecb5172d81',
  'Transitional Glam': '1778731525357-25c95792c27c',
  'Art Deco': '1654086317502-531c0d05919b',
  'Hollywood Regency': '1765834304973-8e38ed47f924',
  'Maximalist': '1650138318699-a7916aced967',
  // Traditional & Classic
  'Traditional': '1505693416388-ac5ce068fe85',
  'Transitional': '1618219740975-d40978bb7378',
  'Victorian': '1780245994710-57d257faa5b9',
  'Art Nouveau': '1779209241464-cf1757d866cc',
  'Arts & Crafts': '1697809899844-24bb7de99a2c',
  'Baroque': '1657763889378-9df569adac11',
  'Neoclassical': '1653652290214-7c45d50d218e',
  'French Country': '1780246032961-6a3e21d7e5dd',
  'Grandmillennial': '1767050387941-b97f0d5a3232',
  'Preppy / Ivy League': '1780394956663-05ab87a150a5',
  // Rustic & Country
  'Rustic': '1696860740767-f4211c9209f4',
  'Farmhouse': '1505691723518-36a5ac3be353',
  'Modern Farmhouse': '1600585152220-90363fe7e115',
  'Cottagecore': '1774612193273-96b6d25a64d7',
  'Shabby Chic': '1602444177581-78462bdf4eeb',
  'Tuscan': '1755442038745-6bdec523753c',
  'Lodge / Cabin': '1782346056252-c3699920bf19',
  'Southwestern': '1528071542637-2ca6095eaab4',
  // Coastal & Tropical
  'Coastal / Hamptons': '1748957368338-ff3224693be3',
  'Mediterranean': '1505576391880-b3f9d713dc4f',
  'Tropical / Balinese': '1683914791868-69e86700fee1',
  // 'Tropical' is the StyleCatalog preset (not an Explore catalogue name); it
  // shares the Tropical / Balinese resort interior, the closest aesthetic.
  'Tropical': '1683914791868-69e86700fee1',
  // Eclectic & Bohemian
  'Bohemian (Boho)': '1622763853951-ded5a33cb724',
  'Eclectic': '1648425731270-ebd373a19149',
  'Maximalist Boho': '1661693800472-b1233625f189',
  'Dark Academia': '1507842217343-583bb7270b66',
  'Cottagecore Eclectic': '1635518989332-15c3ea7b8925',
  // Cultural & Regional
  'Japanese Zen': '1496113329550-ce8886d06d54',
  'Moroccan': '1505577058444-a3dab90d4253',
  'Peranakan / Nyonya': '1709198165282-1dab551df890',
  'Balinese': '1582719478250-c89cae4dc85b',
  'Korean Minimal': '1633839323577-fe4bd3079fab',
  'Indian / Ethnic': '1722957532943-ea42211d665c',
  // Specialty & Modern Aesthetic
  'Muji-style': '1751806524618-feea26c9c28c',
  'Quiet Luxury': '1600210491892-03d54c0aaf87',
  'Old Money Aesthetic': '1780245992135-6d3b6ca77a49',
  'Biophilic': '1773823047253-f393acd0f982',
};

/// The curated photo URL for [styleName], or null when the style has no image
/// (caller should fall back to a neutral placeholder).
String? styleImageUrl(String styleName) {
  final id = _styleImageIds[styleName];
  return id == null ? null : forgeImageUrl(id);
}
