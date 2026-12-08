import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/services/event_log.dart';
import 'package:forgeroom/models/app_notification.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/services/announcements_api.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/utils/notification_prefs.dart';
import 'package:forgeroom/widgets/notifications_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeApi extends AnnouncementsApi {
  _FakeApi(this.items);
  final List<AppNotification> items;

  @override
  Future<List<AppNotification>> fetch({DateTime? since}) async =>
      List.of(items);
}

AppNotification _ann(String id, NotificationCategory category) =>
    AppNotification(
      id: id,
      category: category,
      title: 'title-$id',
      body: 'body-$id',
      createdAt: DateTime.utc(2026, 1, int.parse(id.substring(id.length - 1))),
    );

Future<NotificationsProvider> _loadedProvider(
    List<AppNotification> items) async {
  final provider = NotificationsProvider(api: _FakeApi(items));
  await provider.load();
  await provider.refreshAnnouncements();
  return provider;
}

Widget _harness(NotificationsProvider notifications, DesignFlowProvider flow) {
  return MaterialApp(
    home: MultiProvider(
      providers: [
        ChangeNotifierProvider<NotificationsProvider>.value(value: notifications),
        ChangeNotifierProvider<DesignFlowProvider>.value(value: flow),
      ],
      child: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () =>
                  showNotificationsSheet(ctx, onOpenHistory: () {}),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('sheet shows the feed count badge and item rows', (tester) async {
    final notifications = await _loadedProvider([
      _ann('a1', NotificationCategory.recommendation),
      _ann('a2', NotificationCategory.appUpdate),
    ]);
    final flow = DesignFlowProvider(auth: AuthService());
    EventLog.reset();

    await tester.pumpWidget(_harness(notifications, flow));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(EventLog.pending.map((e) => e['type']), contains('notifications_open'));

    // Header count badge reflects the two feed items...
    expect(find.text('2'), findsOneWidget);
    // ...and each announcement renders as a row.
    expect(find.text('title-a1'), findsOneWidget);
    expect(find.text('title-a2'), findsOneWidget);
  });

  testWidgets('sheet shows the empty state when the feed is empty',
      (tester) async {
    final notifications = await _loadedProvider(const []);
    final flow = DesignFlowProvider(auth: AuthService());

    await tester.pumpWidget(_harness(notifications, flow));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text("You're all caught up"), findsOneWidget);
    expect(find.text('2'), findsNothing);
  });
}
