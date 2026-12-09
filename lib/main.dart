import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'providers/auth_notifier.dart';
import 'providers/design_flow_provider.dart';
import 'providers/notifications_provider.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'services/event_log.dart';
import 'services/hidden_styles.dart';
import 'services/notification_service.dart';
import 'utils/theme.dart';
import 'utils/url_query_stub.dart' if (dart.library.js_interop) 'utils/url_query_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Release builds pass API_BASE_URL with --dart-define, and the web server hides
  // dotfiles, so loading .env there only cost a 404 (agent testers, runs 8 and 9).
  if (const String.fromEnvironment('API_BASE_URL').isEmpty) {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // .env optional in dev
    }
  }

  // Preload the splash fonts so they render on the first frame with correct
  // metrics (avoids a mid-animation font "snap" and keeps the type-in cursor
  // aligned to the real text width on the splash screen).
  try {
    await GoogleFonts.pendingFonts([
      ForgeType.display(fontWeight: FontWeight.w700),
      ForgeType.ui(fontWeight: FontWeight.w400),
    ]).timeout(const Duration(seconds: 2));
  } catch (_) {
    // Falls back to runtime fetch if preload fails/times out.
  }

  final auth = AuthService();
  await auth.loadSession();
  EventLog.start(auth);

  final prevOnError = FlutterError.onError;
  FlutterError.onError = (details) {
    EventLog.addError(details.exception);
    prevOnError?.call(details);
  };
  // false keeps the default reporting.
  PlatformDispatcher.instance.onError = (error, _) {
    EventLog.addError(error);
    return false;
  };

  // Notifications: init the OS channel (no-op off Android), load persisted
  // state, then fetch announcements in the background so we don't block launch.
  await NotificationService.instance.init();
  final notifications = NotificationsProvider();
  await notifications.load();
  unawaited(notifications.refreshAnnouncements());
  unawaited(HiddenStyles.instance.load());

  runApp(ForgeRoomApp(auth: auth, notifications: notifications));
}

class ForgeRoomApp extends StatefulWidget {
  const ForgeRoomApp({
    super.key,
    required this.auth,
    required this.notifications,
  });
  final AuthService auth;
  final NotificationsProvider notifications;

  @override
  State<ForgeRoomApp> createState() => _ForgeRoomAppState();
}

class _ForgeRoomAppState extends State<ForgeRoomApp>
    with WidgetsBindingObserver {
  late final DesignFlowProvider _flow = DesignFlowProvider(auth: widget.auth);
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Opened from the payment return page (?payment=…), or reopened after a checkout.
    final link = Uri.base.queryParameters['payment'];
    if (link != null) clearUrlQuery();
    _checkPayment(link);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flow.dispose();
    super.dispose();
  }

  Future<void> _checkPayment([String? link]) async {
    final msg = await _flow.checkPendingPayment(linkStatus: link);
    if (msg != null) _messenger.currentState?.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check for new announcements whenever the app returns to the foreground.
    if (state == AppLifecycleState.resumed) {
      widget.notifications.refreshAnnouncements();
      _checkPayment(); // back from the bank page
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(EventLog.flush());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthNotifier(widget.auth)),
        ChangeNotifierProvider.value(value: _flow),
        ChangeNotifierProvider.value(value: widget.notifications),
      ],
      child: MaterialApp(
        title: 'ForgeRoom',
        scaffoldMessengerKey: _messenger,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const SplashScreen(),
      ),
    );
  }
}
