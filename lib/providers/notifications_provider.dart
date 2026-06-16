import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_notification.dart';
import '../models/design_report.dart';
import '../services/announcements_api.dart';
import '../services/notification_service.dart';
import '../utils/notification_prefs.dart';

/// Owns the notifications feature end to end:
///   * the per-category toggle state (mirrored to SharedPreferences)
///   * the persisted announcement feed + which ids have been seen
///   * unread bookkeeping for the bell badge
///   * fetching announcements and firing OS notifications for new ones
///
/// Design-completion items are derived from the design [history] passed in by
/// callers (so they stay a single source of truth with History), while
/// announcements are persisted locally so the feed survives offline launches.
class NotificationsProvider extends ChangeNotifier {
  NotificationsProvider({
    AnnouncementsApi? api,
    NotificationService? notifications,
  })  : _api = api ?? const AnnouncementsApi(),
        _notifications = notifications ?? NotificationService.instance;

  final AnnouncementsApi _api;
  final NotificationService _notifications;

  static const _kFeed = 'forge_notif_feed';
  static const _kSeenIds = 'forge_notif_seen_ids';
  static const _kLastFetched = 'forge_notif_last_fetched';
  static const _kLastOpened = 'forge_notif_last_opened';
  static const _kSeeded = 'forge_notif_seeded';

  // Cached toggle state so the feed can be built synchronously.
  final Map<NotificationCategory, bool> _enabled = {
    for (final c in NotificationCategory.values) c: kNotificationDefaultEnabled,
  };

  List<AppNotification> _announcements = [];
  Set<String> _seenIds = {};
  DateTime? _lastFetched;
  DateTime _lastOpened = DateTime.fromMillisecondsSinceEpoch(0);
  bool _seeded = false;
  bool _loaded = false;

  bool isCategoryEnabled(NotificationCategory c) => _enabled[c] ?? true;

  /// Loads persisted state and toggle values. Safe to call repeatedly.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    for (final c in NotificationCategory.values) {
      _enabled[c] = prefs.getBool(c.prefKey) ?? kNotificationDefaultEnabled;
    }

    _announcements = _decodeFeed(prefs.getString(_kFeed));
    _seenIds = (prefs.getStringList(_kSeenIds) ?? const []).toSet();
    _lastFetched = _parseDate(prefs.getString(_kLastFetched));
    _lastOpened = _parseDate(prefs.getString(_kLastOpened)) ??
        DateTime.fromMillisecondsSinceEpoch(0);
    _seeded = prefs.getBool(_kSeeded) ?? false;

    _loaded = true;
    notifyListeners();
  }

  /// Persists a toggle change. When enabling a category we proactively ask for
  /// the OS notification permission so the very next event can be delivered.
  Future<void> setCategoryEnabled(NotificationCategory c, bool value) async {
    _enabled[c] = value;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(c.prefKey, value);

    if (value) {
      await _notifications.ensurePermission();
    }
  }

  /// The merged, toggle-filtered feed, newest first. Design completions come
  /// from [history]; announcements from local state.
  List<AppNotification> feed(List<DesignReport> history) {
    final items = <AppNotification>[
      ..._announcements.where((n) => isCategoryEnabled(n.category)),
    ];

    if (isCategoryEnabled(NotificationCategory.designCompletion)) {
      for (final r in history) {
        items.add(_designItem(r));
      }
    }

    // Dedupe by id (defensive) and sort newest first.
    final byId = <String, AppNotification>{};
    for (final n in items) {
      byId[n.id] = n;
    }
    final sorted = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return sorted.take(50).toList();
  }

  /// Count of feed items newer than the last time the user opened the sheet.
  int unreadCount(List<DesignReport> history) {
    return feed(history).where((n) => n.createdAt.isAfter(_lastOpened)).length;
  }

  /// Marks everything currently visible as read by advancing the unread
  /// boundary to now. Call when the user opens the notifications sheet.
  Future<void> markAllRead() async {
    _lastOpened = DateTime.now();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastOpened, _lastOpened.toIso8601String());
  }

  /// Fires the OS "design ready" notification when that category is enabled.
  /// The feed item itself is derived from History, so nothing is stored here.
  Future<void> onDesignComplete(DesignReport? report) async {
    if (report == null) return;
    notifyListeners(); // let the badge recompute once it lands in history
    if (!isCategoryEnabled(NotificationCategory.designCompletion)) return;
    final item = _designItem(report);
    await _notifications.show(
      id: _notifId(item.id),
      title: 'Your design is ready',
      body: item.title,
      payload: report.id,
    );
  }

  /// Fetches announcements since the last sync and delivers new ones.
  ///
  /// The first ever sync seeds the feed silently (no OS spam, not marked
  /// unread); afterwards, only genuinely new items fire OS notifications.
  Future<void> refreshAnnouncements() async {
    if (!_loaded) await load();
    try {
      final fetched = await _api.fetch(since: _lastFetched);
      if (fetched.isEmpty) return;

      final fresh =
          fetched.where((a) => !_seenIds.contains(a.id)).toList(growable: false);
      if (fresh.isEmpty) return;

      // Oldest first so OS notifications arrive in chronological order.
      final ordered = fresh.reversed.toList();
      for (final a in ordered) {
        _seenIds.add(a.id);
        if (_seeded && isCategoryEnabled(a.category)) {
          await _notifications.show(
            id: _notifId(a.id),
            title: a.title,
            body: a.body,
            payload: a.id,
          );
        }
      }

      _announcements = [..._announcements, ...fresh];
      // Keep the persisted feed bounded, newest first.
      _announcements.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (_announcements.length > 50) {
        _announcements = _announcements.sublist(0, 50);
      }

      final newest = fetched
          .map((a) => a.createdAt)
          .reduce((a, b) => a.isAfter(b) ? a : b);
      _lastFetched = newest;

      if (!_seeded) {
        // Baseline: don't surface the backlog as unread on first run.
        _lastOpened = DateTime.now();
        _seeded = true;
      }

      await _persist();
      notifyListeners();
    } catch (_) {
      // Network/parse failures are non-fatal: the feed shows what it has.
    }
  }

  AppNotification _designItem(DesignReport r) {
    final title = r.title.isEmpty ? 'Your design is ready' : '${r.title} is ready';
    final parts = <String>[
      if (r.roomType.isNotEmpty) r.roomType,
      if (r.style.isNotEmpty) r.style,
    ];
    return AppNotification(
      id: 'design:${r.id ?? r.createdAt?.toIso8601String() ?? title}',
      category: NotificationCategory.designCompletion,
      title: title,
      body: parts.join(' · '),
      createdAt: r.createdAt ?? DateTime.now(),
      payload: r.id,
    );
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kFeed,
      jsonEncode(_announcements.map((n) => n.toJson()).toList()),
    );
    await prefs.setStringList(_kSeenIds, _seenIds.toList());
    await prefs.setBool(_kSeeded, _seeded);
    if (_lastFetched != null) {
      await prefs.setString(_kLastFetched, _lastFetched!.toIso8601String());
    }
    await prefs.setString(_kLastOpened, _lastOpened.toIso8601String());
  }

  List<AppNotification> _decodeFeed(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(AppNotification.fromJson)
          .whereType<AppNotification>()
          .toList();
    } catch (_) {
      return [];
    }
  }

  static DateTime? _parseDate(String? raw) =>
      (raw == null || raw.isEmpty) ? null : DateTime.tryParse(raw);

  // flutter_local_notifications wants a 32-bit int id.
  static int _notifId(String key) => key.hashCode & 0x7fffffff;
}
