import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/furniture_product.dart';
import '../utils/constants.dart';
import '../utils/price_format.dart';
import 'auth_service.dart';

class FurnitureApiService {
  FurnitureApiService(this._auth);
  final AuthService _auth;

  /// [finishes] holds the wanted colour/material per keyword (same order,
  /// '' = any). The search itself stays the bare keyword so the per-keyword
  /// cache keeps hitting; the finish only picks among the results.
  /// [maxPrices] holds the price cap per keyword (null = no cap).
  Future<List<FurnitureProduct>> searchProducts(List<String> keywords,
      {List<String> finishes = const [], List<double?> maxPrices = const []}) async {
    final results = <FurnitureProduct>[];
    // 4 keywords per design: the RapidAPI IKEA plan is only 250 searches/month.
    for (var i = 0; i < keywords.length && i < 4; i++) {
      final keyword = keywords[i].trim();
      if (keyword.isEmpty) continue;
      FurnitureProduct? ikea;
      try {
        ikea = await _searchIkea(keyword, i < finishes.length ? finishes[i] : '',
            i < maxPrices.length ? maxPrices[i] : null);
      } catch (_) {}
      // Quota spent (429), no key, timeout or no match: link to IKEA's own
      // search for this keyword instead of dropping it.
      results.add(ikea ?? _searchLink(keyword));
    }
    return results;
  }

  Future<FurnitureProduct?> _searchIkea(String keyword, String finish, double? maxPrice) async {
    final uri = Uri.parse(
        '${AppConstants.apiBaseUrl}/api/ai/ikea?keyword=${Uri.encodeComponent(keyword)}');
    final res = await http.get(uri, headers: _auth.authHeaders(json: false));
    if (res.statusCode != 200) return null; // incl. 503: no RapidAPI key on backend

    final body = jsonDecode(res.body);
    if (body is! Map<String, dynamic>) return null;
    final List items = (body['products'] as List?) ?? (body['data'] as List?) ?? const [];
    if (items.isEmpty) return null;
    final match = _bestMatch(items, finish, keyword, maxPrice);
    if (match == null) return null; // nothing of this type: link to the search
    final chosen = Map<String, dynamic>.from(match as Map);
    // Same type-matched list as the pick, IKEA order, minus the pick and accessories.
    final alternatives = _typed(items, keyword)
        .whereType<Map>()
        .where((i) => !identical(i, match) && !_isAccessory(i, keyword))
        .take(5)
        .map((i) => _product(Map<String, dynamic>.from(i), keyword))
        .toList();
    return _product(chosen, keyword, alternatives);
  }

  static FurnitureProduct _product(Map<String, dynamic> m, String keyword,
          [List<FurnitureProduct> alternatives = const []]) =>
      FurnitureProduct(
        name: m['name']?.toString() ?? keyword,
        imageUrl: (m['image'] ?? m['imageUrl'])?.toString(),
        price: (m['price'] ?? m['priceText'])?.toString(),
        retailerLink: (m['url'] ?? m['productUrl'])?.toString(),
        retailer: 'IKEA Malaysia',
        alternatives: alternatives,
      );

  // ponytail: name heuristic; upgrade path is IKEA's product-type field.
  static final _accessory = RegExp(
      r'\b(cover|covers|cushion|cushions|leg|legs|slipcover|bedspread|spread|linen|base|shade)\b');

  /// A part or accessory of the piece (cover, leg, lamp base…), unless the
  /// [keyword] itself asks for that word ("cushion cover").
  static bool _isAccessory(Object? item, String keyword) {
    final asked = keyword.toLowerCase();
    return _accessory
        .allMatches('${(item as Map)['name']}'.toLowerCase())
        .any((m) => !asked.contains(m.group(1)!.replaceAll(RegExp(r's$'), '')));
  }

  /// Results whose name names the [keyword] type (every word if any result has
  /// them all, else its last word), in IKEA order.
  static List _typed(List items, String keyword) {
    // Singular stem, so "curtains" also takes "Block-out curtain".
    final type = keyword.toLowerCase().split(' ').where((w) => w.isNotEmpty)
        .map((w) => w.length > 3 && w.endsWith('s') ? w.substring(0, w.length - 1) : w)
        .toList();
    List naming(Iterable<String> words) => items
        .where((i) => i is Map && words.every('${i['name']}'.toLowerCase().contains))
        .toList();
    final full = naming(type);
    return full.isNotEmpty ? full : naming(type.isEmpty ? const [] : [type.last]);
  }

  /// Only results whose name names the [keyword] type compete: every word if
  /// any result has them all, else its last word ("storage box" takes
  /// "KOSINGEN Box"). IKEA's top "bedside table" hit is a chest of drawers and
  /// its top "fountain" hit a water bottle, so with no such result this
  /// returns null. Among those, the first (IKEA relevance order) whose name or
  /// URL slug names the most words of [finish], e.g. "oak" matches
  /// ".../borgeby-coffee-table-oak-veneer-...". No finish or no match keeps the
  /// top one. With a [maxPrice], the type matches priced at or under it
  /// compete; if none is, the cheapest priced one does (unpriced ones never
  /// beat a priced one, and with no prices at all the list is left alone). A patterned or multicolour piece still beats a non-match but
  /// loses to a plain match, unless the finish asks for a pattern.
  static Object? _bestMatch(List items, String finish, String keyword,
      [double? maxPrice]) {
    items = _typed(items, keyword);
    if (items.isEmpty) return null;
    if (maxPrice != null) {
      final real = items
          .where((i) => !_isAccessory(i, keyword))
          .toList();
      if (real.isNotEmpty) items = real;
      double? price(i) => parsePrice((i as Map)['price']?.toString());
      final priced = items.where((i) => price(i) != null).toList();
      if (priced.isNotEmpty) {
        final fits = priced.where((i) => price(i)! <= maxPrice).toList();
        priced.sort((a, b) => price(a)!.compareTo(price(b)!));
        items = fits.isNotEmpty ? fits : [priced.first];
      }
    }
    final f = finish.toLowerCase();
    final words = f.split(RegExp(r'[^a-z-]+')).where((w) => w.length > 2).toList();
    final busy = RegExp(r'pattern|multicolou?r|stripe');
    Object? best = items.first;
    var bestScore = 0.0;
    for (final item in items) {
      if (item is! Map) continue;
      final text = '${item['name']} ${item['url']}'.toLowerCase();
      var score = words
          .where((w) => [w, ..._alike[w] ?? const <String>[]].any(text.contains))
          .length
          .toDouble();
      if (score > 0 && busy.hasMatch(text) && !busy.hasMatch(f)) score -= 0.5;
      if (score > bestScore) {
        best = item;
        bestScore = score;
      }
    }
    return best;
  }

  /// IKEA's names for the same light neutral: a plan asking for "beige" should
  /// also take the plain off-white rug.
  static const _alike = {
    'beige': ['off-white', 'cream', 'natural'],
    'cream': ['off-white', 'beige'],
    'off-white': ['beige', 'cream'],
  };

  FurnitureProduct _searchLink(String keyword) => FurnitureProduct(
        name: _titleCase(keyword),
        retailerLink: 'https://www.ikea.com/my/en/search/?q=${Uri.encodeComponent(keyword)}',
        retailer: 'Search on IKEA Malaysia',
      );

  String _titleCase(String s) {
    if (s.isEmpty) return s;
    return s.split(' ').map((w) =>
      w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}'
    ).join(' ');
  }
}