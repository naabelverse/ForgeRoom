import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/app_notification.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/services/announcements_api.dart';
import 'package:forgeroom/utils/notification_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Returns canned announcements and honours the `since` filter so the provider's
/// incremental sync can be exercised without a backend.
class _FakeApi extends AnnouncementsApi {
  _FakeApi(this.items);
  List<AppNotification> items;
  int calls = 0;

  @override
  Future<List<AppNotification>> fetch({DateTime? since}) async {
    calls++;
    if (since == null) return List.of(items);
    return items.where((a) => a.createdAt.isAfter(since)).toList();
  }
}

AppNotification _ann(
  String id,
  NotificationCategory category,
  DateTime createdAt,
) =>
    AppNotification(
      id: id,
      category: category,
      title: 'title-$id',
      body: 'body-$id',
      createdAt: createdAt,
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Force the OS notification layer into its no-op path so tests never touch
    // the (absent) platform plugin.
    debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('announcements appear in the feed after a refresh', () async {
    final api = _FakeApi([
      _ann('a', NotificationCategory.recommendation, DateTime.utc(2026, 1, 1)),
      _ann('b', NotificationCategory.appUpdate, DateTime.utc(2026, 1, 2)),
    ]);
    final provider = NotificationsProvider(api: api);
    await provider.load();
    await provider.refreshAnnouncements();

    final feed = provider.feed(const []);
    expect(feed.map((n) => n.id), containsAll(['a', 'b']));
    // Newest first.
    expect(feed.first.id, 'b');
  });

  test('dedupes announcements across repeated refreshes', () async {
    final api = _FakeApi([
      _ann('a', NotificationCategory.recommendation, DateTime.utc(2026, 1, 1)),
    ]);
    final provider = NotificationsProvider(api: api);
    await provider.load();
    await provider.refreshAnnouncements();
    await provider.refreshAnnouncements();

    final feed = provider.feed(const []);
    expect(feed.where((n) => n.id == 'a'), hasLength(1));
  });

  test('a disabled category is hidden from the feed', () async {
    final api = _FakeApi([
      _ann('a', NotificationCategory.recommendation, DateTime.utc(2026, 1, 1)),
      _ann('b', NotificationCategory.appUpdate, DateTime.utc(2026, 1, 2)),
    ]);
    final provider = NotificationsProvider(api: api);
    await provider.load();
    await provider.refreshAnnouncements();

    await provider.setCategoryEnabled(NotificationCategory.appUpdate, false);

    final ids = provider.feed(const []).map((n) => n.id).toList();
    expect(ids, contains('a'));
    expect(ids, isNot(contains('b')));
  });

  test('first sync seeds silently; a later item becomes unread', () async {
    final api = _FakeApi([
      _ann('a', NotificationCategory.recommendation, DateTime.utc(2026, 1, 1)),
    ]);
    final provider = NotificationsProvider(api: api);
    await provider.load();
    await provider.refreshAnnouncements();

    // Backlog seeded on first run should not spam the unread badge.
    expect(provider.unreadCount(const []), 0);

    // A genuinely new announcement (dated in the future) arrives on next sync.
    api.items = [
      ...api.items,
      _ann('b', NotificationCategory.appUpdate,
          DateTime.now().add(const Duration(days: 1))),
    ];
    await provider.refreshAnnouncements();

    expect(provider.unreadCount(const []), greaterThan(0));
  });
}
