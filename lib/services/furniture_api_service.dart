import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/furniture_product.dart';
import '../utils/constants.dart';
import 'auth_service.dart';

class FurnitureApiService {
  FurnitureApiService(this._auth);
  final AuthService _auth;

  /// [finishes] holds the wanted colour/material per keyword (same order,
  /// '' = any). The search itself stays the bare keyword so the per-keyword
  /// cache keeps hitting; the finish only picks among the results.
  Future<List<FurnitureProduct>> searchProducts(List<String> keywords,
      {List<String> finishes = const []}) async {
    final results = <FurnitureProduct>[];
    // 4 keywords + at most 2 finish re-searches per design: the RapidAPI IKEA
    // plan is only 250 searches/month.
    var reSearches = 2;
    for (var i = 0; i < keywords.length && i < 4; i++) {
      final keyword = keywords[i].trim();
      if (keyword.isEmpty) continue;
      final finish = i < finishes.length ? finishes[i].trim() : '';
      FurnitureProduct? ikea;
      var failed = false;
      try {
        ikea = await _searchIkea(keyword, finish);
      } catch (_) {
        failed = true;
      }
      // The search worked but nothing is in the planned finish: search once
      // more with the finish ("rattan bar stool"). Not after a failure (quota,
      // timeout), which a second call would only repeat.
      if (ikea == null && !failed && finish.isNotEmpty && reSearches > 0) {
        reSearches--;
        try {
          ikea = await _searchIkea('$finish $keyword', finish);
        } catch (_) {}
      }
      // Quota spent (429), no key, timeout, no result, or none in the planned
      // finish: link to IKEA's own search (e.g. "rattan bar stool") rather than
      // list a piece that contradicts the plan and the render.
      results.add(ikea ?? _searchLink(finish.isEmpty ? keyword : '$finish $keyword'));
    }
    return results;
  }

  Future<FurnitureProduct?> _searchIkea(String keyword, String finish) async {
    final uri = Uri.parse(
        '${AppConstants.apiBaseUrl}/api/ai/ikea?keyword=${Uri.encodeComponent(keyword)}');
    final res = await http.get(uri, headers: _auth.authHeaders(json: false));
    // incl. 503 (no RapidAPI key) and 429 (quota spent)
    if (res.statusCode != 200) throw Exception('IKEA search failed (${res.statusCode})');

    final body = jsonDecode(res.body);
    if (body is! Map<String, dynamic>) return null;
    final List items = (body['products'] as List?) ?? (body['data'] as List?) ?? const [];
    if (items.isEmpty) return null;
    final pick = _bestMatch(items, finish);
    if (pick == null) return null;
    final first = Map<String, dynamic>.from(pick as Map);
    return FurnitureProduct(
      name: first['name']?.toString() ?? keyword,
      imageUrl: (first['image'] ?? first['imageUrl'])?.toString(),
      price: (first['price'] ?? first['priceText'])?.toString(),
      retailerLink: (first['url'] ?? first['productUrl'])?.toString(),
      retailer: 'IKEA Malaysia',
    );
  }

  /// The first result (IKEA relevance order) whose name or URL slug names the
  /// most words of [finish], e.g. "oak" matches ".../borgeby-coffee-table-oak-veneer-...".
  /// No finish keeps the top result; a finish nothing matches gives null. A patterned or multicolour
  /// piece still beats a non-match but loses to a plain match, unless the
  /// finish asks for a pattern.
  static Object? _bestMatch(List items, String finish) {
    final f = finish.toLowerCase();
    final words = f.split(RegExp(r'[^a-z-]+')).where((w) => w.length > 2).toList();
    final busy = RegExp(r'pattern|multicolou?r|stripe');
    Object? best = words.isEmpty ? items.first : null;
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