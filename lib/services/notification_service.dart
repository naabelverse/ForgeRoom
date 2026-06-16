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
  // Whether we've already shown the system permission dialog this session.
  // Android never re-prompts after a decision, so asking again is pointless.
  bool _permissionRequested = false;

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

  /// Ensures the Android 13+ POST_NOTIFICATIONS runtime permission is in place.
  /// Returns true if notifications are allowed (or not required), false if the
  /// user has denied them. No-op → true on unsupported platforms.
  ///
  /// Idempotent and cheap to call repeatedly: it first checks the *current*
  /// status (which also picks up a grant the user made later in system
  /// settings) and only ever shows the system dialog once per session, since
  /// Android won't re-prompt after a decision anyway.
  Future<bool> ensurePermission() async {
    if (!_supported) return true;
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return true;
    try {
      // Already allowed (granted earlier, or toggled on in system settings).
      if (await android.areNotificationsEnabled() ?? false) return true;
      // Not allowed yet: ask once. A repeat call after a denial is a silent
      // no-op at the OS level, so short-circuit to avoid awaiting it again.
      if (_permissionRequested) return false;
      _permissionRequested = true;
      return await android.requestNotificationsPermission() ?? false;
    } catch (_) {
      // Treat any platform hiccup as "not granted" rather than crashing.
      return false;
    }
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
      // Ask for (or confirm) permission at the moment we actually need it. This
      // is what makes default-on fresh installs work: the first notification —
      // normally a design completion — triggers the prompt. If the user has
      // denied it, skip delivery silently; the in-app feed is the source of
      // truth either way.
      if (!await ensurePermission()) return;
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
