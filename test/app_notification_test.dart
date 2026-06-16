import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/models/app_notification.dart';
import 'package:forgeroom/utils/notification_prefs.dart';

void main() {
  group('AppNotification', () {
    test('toJson/fromJson round-trips all fields', () {
      final n = AppNotification(
        id: 'abc123',
        category: NotificationCategory.recommendation,
        title: 'New picks',
        body: 'Fresh Scandinavian furniture',
        createdAt: DateTime.utc(2026, 6, 16, 10, 30),
        read: true,
        payload: 'design-1',
      );

      final restored = AppNotification.fromJson(n.toJson());

      expect(restored, isNotNull);
      expect(restored!.id, 'abc123');
      expect(restored.category, NotificationCategory.recommendation);
      expect(restored.title, 'New picks');
      expect(restored.body, 'Fresh Scandinavian furniture');
      expect(restored.createdAt, DateTime.utc(2026, 6, 16, 10, 30));
      expect(restored.read, true);
      expect(restored.payload, 'design-1');
    });

    test('fromJson returns null when required fields are missing', () {
      expect(AppNotification.fromJson({'title': 'x'}), isNull);
    });

    test('fromJson returns null for an unknown category', () {
      final json = {
        'id': '1',
        'category': 'not_a_real_category',
        'title': 't',
        'body': 'b',
        'createdAt': DateTime.utc(2026).toIso8601String(),
      };
      expect(AppNotification.fromJson(json), isNull);
    });

    test('copyWith updates only the read flag', () {
      final n = AppNotification(
        id: '1',
        category: NotificationCategory.appUpdate,
        title: 't',
        body: 'b',
        createdAt: DateTime.utc(2026),
      );
      final marked = n.copyWith(read: true);
      expect(marked.read, true);
      expect(marked.id, n.id);
      expect(marked.title, n.title);
    });
  });

  group('notificationCategoryForType', () {
    test('maps known backend types', () {
      expect(notificationCategoryForType('recommendation'),
          NotificationCategory.recommendation);
      expect(notificationCategoryForType('app_update'),
          NotificationCategory.appUpdate);
    });

    test('returns null for unknown types', () {
      expect(notificationCategoryForType('mystery'), isNull);
    });
  });
}
