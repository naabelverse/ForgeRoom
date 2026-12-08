import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/constants.dart';

/// Style names an admin has hidden. Fetched once at start from the public
/// `GET /api/styles`; on any failure everything stays shown.
class HiddenStyles extends ChangeNotifier {
  HiddenStyles();
  static final HiddenStyles instance = HiddenStyles();

  Set<String> _hidden = {};

  bool isShown(String name) => !_hidden.contains(name);

  List<String> visible(Iterable<String> names) => names.where(isShown).toList();

  Future<void> load({http.Client? client}) async {
    final c = client ?? http.Client();
    try {
      final res = await c.get(Uri.parse('${AppConstants.apiBaseUrl}/api/styles'),
          headers: {'Accept': 'application/json'}).timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return;
      final list = (jsonDecode(res.body) as Map<String, dynamic>)['hidden'] as List;
      setHidden(list.map((e) => e.toString()));
    } catch (_) {
      // Keep the current set; hiding is best-effort.
    } finally {
      if (client == null) c.close();
    }
  }

  @visibleForTesting
  void setHidden(Iterable<String> names) {
    final next = names.toSet();
    if (setEquals(next, _hidden)) return;
    _hidden = next;
    notifyListeners();
  }
}
