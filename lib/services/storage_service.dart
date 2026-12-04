import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../models/design_report.dart';
import '../utils/constants.dart';
import 'auth_service.dart';

class StorageService {
  StorageService(this._auth);
  final AuthService _auth;

  Future<List<DesignReport>> fetchHistory() async {
    final res = await http.get(
      Uri.parse('${AppConstants.apiBaseUrl}/api/designs'),
      headers: _auth.authHeaders(json: false),
    );
    if (res.statusCode != 200) throw _err(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final designs = (body['designs'] as List?) ?? [];
    return designs
        .whereType<Map<String, dynamic>>()
        .map(DesignReport.fromJson)
        .toList();
  }

  /// Uploads raw image bytes to the backend image store and returns the public
  /// URL the file is served from. Returns null on failure (caller stays graceful).
  Future<String?> uploadImage(Uint8List bytes,
      {String contentType = 'image/png'}) async {
    final headers = _auth.authHeaders(json: false);
    headers['Content-Type'] = contentType;
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/images'),
      headers: headers,
      body: bytes,
    );
    if (res.statusCode != 201) throw _err(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return body['url']?.toString();
  }

  Future<DesignReport> saveDesign(DesignReport report) async {
    final res = await http.post(
      Uri.parse('${AppConstants.apiBaseUrl}/api/designs'),
      headers: _auth.authHeaders(),
      body: jsonEncode(report.toJson()),
    );
    if (res.statusCode != 201) throw _err(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return DesignReport.fromJson(body['design'] as Map<String, dynamic>);
  }

  Future<List<DesignReport>> getFavourites() async {
    final res = await http.get(
      Uri.parse('${AppConstants.apiBaseUrl}/api/designs/favourites'),
      headers: _auth.authHeaders(json: false),
    );
    if (res.statusCode != 200) throw _err(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final designs = (body['designs'] as List?) ?? [];
    return designs
        .whereType<Map<String, dynamic>>()
        .map(DesignReport.fromJson)
        .toList();
  }

  /// Flips the favourite flag server-side and returns the updated design.
  Future<DesignReport> toggleFavourite(String reportId) async {
    final res = await http.patch(
      Uri.parse('${AppConstants.apiBaseUrl}/api/designs/$reportId/favourite'),
      headers: _auth.authHeaders(json: false),
    );
    if (res.statusCode != 200) throw _err(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return DesignReport.fromJson(body['design'] as Map<String, dynamic>);
  }

  Future<void> setBought(String designId, int index, bool bought) async {
    final res = await http.patch(
      Uri.parse('${AppConstants.apiBaseUrl}/api/designs/$designId/furniture/$index/bought'),
      headers: _auth.authHeaders(),
      body: jsonEncode({'bought': bought}),
    );
    if (res.statusCode != 200) throw _err(res);
  }

  Future<DesignReport> swapPiece(String designId, int index, int alternative) =>
      _patchDesign('$designId/furniture/$index/swap', {'alternative': alternative});

  Future<DesignReport> setRender(String designId, String url) =>
      _patchDesign('$designId/render', {'generatedImageUrl': url});

  Future<DesignReport> _patchDesign(String path, Map<String, dynamic> data) async {
    final res = await http.patch(
      Uri.parse('${AppConstants.apiBaseUrl}/api/designs/$path'),
      headers: _auth.authHeaders(),
      body: jsonEncode(data),
    );
    if (res.statusCode != 200) throw _err(res);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return DesignReport.fromJson(body['design'] as Map<String, dynamic>);
  }

  Future<void> deleteDesign(String id) async {
    final res = await http.delete(
      Uri.parse('${AppConstants.apiBaseUrl}/api/designs/$id'),
      headers: _auth.authHeaders(json: false),
    );
    if (res.statusCode != 200) throw _err(res);
  }

  Exception _err(http.Response res) {
    try {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      return Exception(body['error']?.toString() ?? 'Request failed (${res.statusCode}).');
    } catch (_) {
      return Exception('Request failed (${res.statusCode}).');
    }
  }
}