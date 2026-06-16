import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Thin wrapper over flutter_local_notifications for OS-level (system tray)
/// notifications. Android is the real target; on web and other platforms every
/// method is a safe no-op so the in-app feed keeps working unchanged.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'forge_default';
  static const String _channelName = 'ForgeRoom';
  static const String _channelDescription =
      'Design completions, recommendations and app updates.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  /// OS notifications are only wired up for Android. Everything else (web,
  /// desktop, iOS without extra setup) falls through to no-ops.
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Initializes the plugin and registers the Android channel. Idempotent and
  /// safe to call on unsupported platforms.
  Future<void> init() async {
    if (!_supported || _initialized) return;
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings);

    const channel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDescription,
      importance: Importance.high,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    _initialized = true;
  }

  /// Requests the Android 13+ POST_NOTIFICATIONS runtime permission. Returns
  /// true if granted (or not required), false if denied. No-op → true on
  /// unsupported platforms.
  Future<bool> ensurePermission() async {
    if (!_supported) return true;
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    final granted = await android.requestNotificationsPermission();
    return granted ?? true;
  }

  /// Shows a single OS notification. No-op on unsupported platforms or if the
  /// plugin failed to initialize. Never throws to its caller.
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_supported) return;
    try {
      await init();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await _plugin.show(id, title, body, details, payload: payload);
    } catch (_) {
      // OS delivery is best-effort; the in-app feed is the source of truth.
    }
  }
}
