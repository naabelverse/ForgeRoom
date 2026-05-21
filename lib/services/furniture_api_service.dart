import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/furniture_product.dart';
import '../utils/constants.dart';

class FurnitureApiService {
  Future<List<FurnitureProduct>> searchProducts(List<String> keywords) async {
    final results = <FurnitureProduct>[];
    for (final raw in keywords.take(6)) {
      final keyword = raw.trim();
      if (keyword.isEmpty) continue;
      try {
        final ikea = await _searchIkea(keyword);
        if (ikea != null) results.add(ikea);
      } catch (_) {
        // fall through to mock
      }
    }
    if (results.isEmpty) {
      return _mockResults(keywords);
    }
    return results;
  }

  Future<FurnitureProduct?> _searchIkea(String keyword) async {
    final apiKey = AppConstants.zylaApiKey;
    if (apiKey.isEmpty) return null;

    final uri = Uri.parse(
        'https://zylalabs.com/api/2543/ikea+product+details+api/2557/search?keyword=${Uri.encodeComponent(keyword)}&country=my');
    final res = await http.get(uri, headers: {
      'Authorization': 'Bearer $apiKey',
    });
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    if (body is! Map<String, dynamic>) return null;
    final List items = (body['products'] as List?) ?? (body['data'] as List?) ?? const [];
    if (items.isEmpty) return null;
    final first = Map<String, dynamic>.from(items.first as Map);
    return FurnitureProduct(
      name: first['name']?.toString() ?? keyword,
      imageUrl: (first['image'] ?? first['imageUrl'])?.toString(),
      price: (first['price'] ?? first['priceText'])?.toString(),
      retailerLink: (first['url'] ?? first['productUrl'])?.toString(),
      retailer: 'IKEA Malaysia',
    );
  }

  List<FurnitureProduct> _mockResults(List<String> keywords) {
    return keywords.take(5).map((k) => FurnitureProduct(
          name: '${_titleCase(k)} (sample)',
          imageUrl: null,
          price: 'RM —',
          retailerLink: 'https://www.ikea.com/my/en/search/?q=${Uri.encodeComponent(k)}',
          retailer: 'IKEA Malaysia',
        )).toList();
  }

  String _titleCase(String s) {
    if (s.isEmpty) return s;
    return s.split(' ').map((w) =>
      w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}'
    ).join(' ');
  }
}