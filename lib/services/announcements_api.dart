import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/app_notification.dart';
import '../utils/constants.dart';
import '../utils/notification_prefs.dart';

/// Fetches broadcast announcements from the backend and maps them to feed
/// items. Public endpoint (no auth). Unknown `type` values are skipped so the
/// client stays forward-compatible with future announcement kinds.
class AnnouncementsApi {
  const AnnouncementsApi();

  /// Returns announcements as [AppNotification]s, newest first. When [since] is
  /// given, only items created after it are returned (server-side filter).
  Future<List<AppNotification>> fetch({DateTime? since}) async {
    final params = <String, String>{};
    if (since != null) params['since'] = since.toUtc().toIso8601String();

    final uri = Uri.parse('${AppConstants.apiBaseUrl}/api/announcements')
        .replace(queryParameters: params.isEmpty ? null : params);

    final res = await http.get(uri, headers: {'Accept': 'application/json'});
    if (res.statusCode != 200) {
      throw Exception('Failed to load announcements (${res.statusCode}).');
    }

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (body['announcements'] as List?) ?? const [];

    final items = <AppNotification>[];
    for (final raw in list.whereType<Map<String, dynamic>>()) {
      final type = raw['type']?.toString() ?? '';
      final category = notificationCategoryForType(type);
      final id = raw['id']?.toString();
      final createdAt = DateTime.tryParse(raw['createdAt']?.toString() ?? '');
      if (category == null || id == null || createdAt == null) continue;

      items.add(AppNotification(
        id: id,
        category: category,
        title: raw['title']?.toString() ?? '',
        body: raw['body']?.toString() ?? '',
        createdAt: createdAt,
      ));
    }
    return items;
  }
}
