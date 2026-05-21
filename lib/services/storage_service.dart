import 'dart:convert';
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