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
  static const _kDesignFeed = 'forge_notif_design_feed';
  static const _kSeenIds = 'forge_notif_seen_ids';
  static const _kLastFetched = 'forge_notif_last_fetched';
  static const _kLastOpened = 'forge_notif_last_opened';
  static const _kSeeded = 'forge_notif_seeded';

  // Upper bound for the dedup set so it can't grow without limit. When the cap
  // is hit we keep only the ids still present in the (bounded) announcement
  // feed — the server's `since` filter guarantees older ones are never re-sent.
  static const _kSeenCap = 200;

  // Cached toggle state so the feed can be built synchronously.
  final Map<NotificationCategory, bool> _enabled = {
    for (final c in NotificationCategory.values) c: kNotificationDefaultEnabled,
  };

  List<AppNotification> _announcements = [];
  // Design completions recorded at the moment they finish (and the moment the
  // OS notification fires), so the in-app feed always mirrors what we notified
  // about — independent of whether the design is later saved to History.
  List<AppNotification> _designCompletions = [];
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
    _designCompletions = _decodeFeed(prefs.getString(_kDesignFeed));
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
  ///
  /// Returns whether OS notifications are allowed after the change: `true` when
  /// disabling, or when enabling and permission is granted/not required;
  /// `false` only when the user is enabling but has denied the OS permission.
  /// Callers use this to surface a "notifications are blocked" hint.
  Future<bool> setCategoryEnabled(NotificationCategory c, bool value) async {
    _enabled[c] = value;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(c.prefKey, value);

    // The toggle is already saved above, so a denied permission never costs the
    // user their setting. Only the enable path needs the OS permission.
    if (value) {
      return _notifications.ensurePermission();
    }
    return true;
  }

  /// The merged, toggle-filtered feed, newest first. Both sources are local
  /// state: design completions recorded by [onDesignComplete] and announcements
  /// fetched from the backend. Sourcing design rows from recorded completions
  /// (rather than mutable History) is what keeps the feed consistent with what
  /// was actually notified — an OS notification can never point to a row that
  /// isn't here.
  List<AppNotification> feed() {
    final items = <AppNotification>[
      ..._announcements.where((n) => isCategoryEnabled(n.category)),
      if (isCategoryEnabled(NotificationCategory.designCompletion))
        ..._designCompletions,
    ];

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
  int unreadCount() {
    return feed().where((n) => n.createdAt.isAfter(_lastOpened)).length;
  }

  /// Marks everything currently visible as read by advancing the unread
  /// boundary to now. Call when the user opens the notifications sheet.
  Future<void> markAllRead() async {
    _lastOpened = DateTime.now();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastOpened, _lastOpened.toIso8601String());
  }

  /// Records a finished design and raises the OS "design ready" notification.
  ///
  /// The feed item is recorded here (and persisted) regardless of the toggle or
  /// OS permission, so the bell/feed reflect the completion immediately and the
  /// OS notification can never point to a row that's missing from the feed.
  /// Toggle filtering happens at display time, exactly like announcements; the
  /// OS notification is the only part gated by the toggle.
  Future<void> onDesignComplete(DesignReport? report) async {
    if (report == null) return;
    final item = _designItem(report);
    _recordDesignCompletion(item);
    notifyListeners();
    await _persist();

    if (!isCategoryEnabled(NotificationCategory.designCompletion)) return;
    await _notifications.show(
      id: _notifId(item.id),
      title: 'Your design is ready',
      body: item.title,
      payload: report.id,
    );
  }

  /// Inserts (or refreshes) a design-completion feed item, deduped by id so a
  /// double-fire collapses to one, newest-first and bounded like the feed.
  void _recordDesignCompletion(AppNotification item) {
    final byId = {for (final n in _designCompletions) n.id: n};
    byId[item.id] = item;
    _designCompletions = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (_designCompletions.length > 50) {
      _designCompletions = _designCompletions.sublist(0, 50);
    }
  }

  /// Promotes a recorded (unsaved) design completion to its saved form once the
  /// user saves it. The row is re-keyed by the design id and gains that id as
  /// its payload, which is what lets the feed route it to History. No-op when
  /// the completion isn't currently in the feed (e.g. it aged out) — the feed
  /// is a forward-only log, so we never resurrect old designs here.
  Future<void> onDesignSaved(DesignReport saved) async {
    final id = saved.id;
    if (id == null) return;
    // Reconstruct the key the unsaved completion was filed under. The saved
    // report carries the client [localId] (preserved across the backend save),
    // so same-title designs match unambiguously; title is the legacy fallback
    // for rows minted before localId existed.
    final unsavedId = saved.localId != null
        ? 'design:local:${saved.localId}'
        : 'design:${_designTitleLine(saved.title)}';
    final hasUnsaved =
        _designCompletions.any((n) => n.id == unsavedId && n.payload == null);
    if (!hasUnsaved) return;

    final savedItem = _designItem(saved); // id: design:<id>, payload: id
    final byId = {for (final n in _designCompletions) n.id: n};
    byId.remove(unsavedId);
    byId[savedItem.id] = savedItem;
    _designCompletions = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
    await _persist();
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

      // Bound the dedup set. Older ids can be dropped safely because the next
      // fetch uses `since: _lastFetched`, so the server never re-sends them.
      if (_seenIds.length > _kSeenCap) {
        _seenIds = _announcements.map((a) => a.id).toSet();
      }

      await _persist();
      notifyListeners();
    } catch (_) {
      // Network/parse failures are non-fatal: the feed shows what it has.
    }
  }

  /// The headline shown for a finished design. Kept as a helper so the feed
  /// item id stays in sync with how we reconstruct the key in [onDesignSaved].
  static String _designTitleLine(String rawTitle) =>
      rawTitle.isEmpty ? 'Your design is ready' : '$rawTitle is ready';

  /// The stable identity a design's feed row is keyed by. A saved design uses
  /// its backend [id]; an unsaved one uses the client-minted [localId] — unique
  /// per generation, so two unsaved designs that share a title stay distinct
  /// rows. The createdAt/title tail only catches legacy reports that predate
  /// localId; real completions always carry one.
  static String _designKey(DesignReport r) {
    if (r.id != null) return r.id!;
    if (r.localId != null) return 'local:${r.localId}';
    return r.createdAt?.toIso8601String() ?? _designTitleLine(r.title);
  }

  AppNotification _designItem(DesignReport r) {
    final title = _designTitleLine(r.title);
    final parts = <String>[
      if (r.roomType.isNotEmpty) r.roomType,
      if (r.style.isNotEmpty) r.style,
    ];
    return AppNotification(
      id: 'design:${_designKey(r)}',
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
    await prefs.setString(
      _kDesignFeed,
      jsonEncode(_designCompletions.map((n) => n.toJson()).toList()),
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
