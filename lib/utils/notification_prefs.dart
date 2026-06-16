/// The three notification categories surfaced in Profile → Notifications,
/// shared across the preferences sheet, the in-app feed, and OS delivery so a
/// single toggle controls every layer for that category.
enum NotificationCategory { designCompletion, recommendation, appUpdate }

extension NotificationCategoryX on NotificationCategory {
  /// SharedPreferences key for this category's on/off toggle. These keys match
  /// the values originally written inline by the Profile preferences sheet, so
  /// existing saved choices keep working.
  String get prefKey {
    switch (this) {
      case NotificationCategory.designCompletion:
        return 'forge_notif_design_alerts';
      case NotificationCategory.recommendation:
        return 'forge_notif_recommendation_updates';
      case NotificationCategory.appUpdate:
        return 'forge_notif_app_updates';
    }
  }

  /// The backend `Announcement.type` string for the server-driven categories.
  /// Design completion is a local in-app event and has no server type.
  String? get announcementType {
    switch (this) {
      case NotificationCategory.recommendation:
        return 'recommendation';
      case NotificationCategory.appUpdate:
        return 'app_update';
      case NotificationCategory.designCompletion:
        return null;
    }
  }
}

/// Categories are opt-in by default, mirroring a fresh install.
const bool kNotificationDefaultEnabled = true;

/// Maps a backend announcement `type` string to its category, or null if the
/// type is unknown (forward-compatible: unknown types are ignored).
NotificationCategory? notificationCategoryForType(String type) {
  switch (type) {
    case 'recommendation':
      return NotificationCategory.recommendation;
    case 'app_update':
      return NotificationCategory.appUpdate;
    default:
      return null;
  }
}
