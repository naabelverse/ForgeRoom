import '../utils/notification_prefs.dart';

/// A single item in the in-app notifications feed (the bell). Items come from
/// two sources that are unified here:
///   * design completions — created locally when a design finishes generating
///   * announcements        — fetched from the backend (recommendation / app_update)
///
/// Items are persisted to SharedPreferences (as JSON) so the feed survives
/// restarts and offline launches.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.payload,
  });

  /// Stable id. For announcements this is the backend `_id`; for design
  /// completions it is `design:<designId>` so duplicates collapse.
  final String id;
  final NotificationCategory category;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;

  /// Optional routing hint — e.g. a design id the row can open in History.
  final String? payload;

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        category: category,
        title: title,
        body: body,
        createdAt: createdAt,
        read: read ?? this.read,
        payload: payload,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.name,
        'title': title,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'read': read,
        'payload': payload,
      };

  static AppNotification? fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString();
    final categoryName = json['category']?.toString();
    final createdAtRaw = json['createdAt']?.toString();
    if (id == null || categoryName == null || createdAtRaw == null) return null;

    NotificationCategory? category;
    for (final c in NotificationCategory.values) {
      if (c.name == categoryName) {
        category = c;
        break;
      }
    }
    final createdAt = DateTime.tryParse(createdAtRaw);
    if (category == null || createdAt == null) return null;

    return AppNotification(
      id: id,
      category: category,
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      createdAt: createdAt,
      read: json['read'] == true,
      payload: json['payload']?.toString(),
    );
  }
}
