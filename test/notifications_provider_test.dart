import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/app_notification.dart';
import 'package:forgeroom/models/design_report.dart';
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

    final feed = provider.feed();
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

    final feed = provider.feed();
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

    final ids = provider.feed().map((n) => n.id).toList();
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
    expect(provider.unreadCount(), 0);

    // A genuinely new announcement (dated in the future) arrives on next sync.
    api.items = [
      ...api.items,
      _ann('b', NotificationCategory.appUpdate,
          DateTime.now().add(const Duration(days: 1))),
    ];
    await provider.refreshAnnouncements();

    expect(provider.unreadCount(), greaterThan(0));
  });

  test('a completed design is recorded in the feed and bumps unread', () async {
    final provider = NotificationsProvider(api: _FakeApi(const []));
    await provider.load();

    await provider.onDesignComplete(_report('Cozy Loft'));

    final feed = provider.feed();
    expect(
      feed.where((n) => n.category == NotificationCategory.designCompletion),
      hasLength(1),
    );
    expect(feed.first.title, contains('Cozy Loft'));
    expect(provider.unreadCount(), greaterThan(0));
  });

  test('a repeated completion of the same design does not duplicate', () async {
    final provider = NotificationsProvider(api: _FakeApi(const []));
    await provider.load();

    final report = _report('Cozy Loft');
    await provider.onDesignComplete(report);
    await provider.onDesignComplete(report);

    expect(
      provider
          .feed()
          .where((n) => n.category == NotificationCategory.designCompletion),
      hasLength(1),
    );
  });

  test('a completed design survives a reload (persisted)', () async {
    final first = NotificationsProvider(api: _FakeApi(const []));
    await first.load();
    await first.onDesignComplete(_report('Cozy Loft'));

    // A fresh provider backed by the same (mock) SharedPreferences should see
    // the recorded completion without any network.
    final second = NotificationsProvider(api: _FakeApi(const []));
    await second.load();
    expect(
      second
          .feed()
          .where((n) => n.category == NotificationCategory.designCompletion),
      hasLength(1),
    );
  });

  test('saving a completed design makes its feed row navigable', () async {
    final provider = NotificationsProvider(api: _FakeApi(const []));
    await provider.load();

    await provider.onDesignComplete(_report('Cozy Loft'));
    final before = provider.feed().firstWhere(
        (n) => n.category == NotificationCategory.designCompletion);
    expect(before.payload, isNull); // unsaved → non-navigable

    await provider.onDesignSaved(_report('Cozy Loft', id: 'srv-1'));

    final after = provider
        .feed()
        .where((n) => n.category == NotificationCategory.designCompletion);
    expect(after, hasLength(1)); // replaced in place, not duplicated
    expect(after.first.payload, 'srv-1'); // saved → navigable
  });

  test('two unsaved completions with identical titles promote the right row',
      () async {
    final provider = NotificationsProvider(api: _FakeApi(const []));
    await provider.load();

    // Two distinct designs that happen to share a title. The stable localId is
    // what keeps them apart; with title-only keying the second would have
    // collapsed onto the first.
    await provider.onDesignComplete(_report('Cozy Loft', localId: 'A'));
    await provider.onDesignComplete(_report('Cozy Loft', localId: 'B'));

    final completions = provider
        .feed()
        .where((n) => n.category == NotificationCategory.designCompletion)
        .toList();
    expect(completions, hasLength(2)); // both rows survive
    expect(completions.every((n) => n.payload == null), isTrue); // none saved

    // Saving design B must promote B's row only, leaving A untouched.
    await provider
        .onDesignSaved(_report('Cozy Loft', id: 'srv-B', localId: 'B'));

    final navigable = provider
        .feed()
        .where((n) =>
            n.category == NotificationCategory.designCompletion &&
            n.payload != null)
        .toList();
    expect(navigable, hasLength(1)); // exactly one row promoted
    expect(navigable.first.payload, 'srv-B'); // and it is B, not A

    // A's row is still present and still unsaved.
    final stillUnsaved = provider
        .feed()
        .where((n) =>
            n.category == NotificationCategory.designCompletion &&
            n.payload == null)
        .toList();
    expect(stillUnsaved, hasLength(1));
  });
}

DesignReport _report(String title, {String? id, String? localId}) =>
    DesignReport(
      id: id,
      localId: localId,
      title: title,
      roomType: 'Living Room',
      style: 'Boho',
      description: '',
      dimensions: const RoomDimensions(lengthM: 4, widthM: 3, heightM: 2.8),
      vlmAnalysis: '',
      layoutRecommendations: const [],
      colorPalette: const [],
      decorationIdeas: const [],
      furniture: const [],
    );
