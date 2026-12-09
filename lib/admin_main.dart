import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'admin/admin_api.dart';
import 'admin/admin_session.dart';
import 'admin/screens/activity_screen.dart';
import 'admin/screens/admins_screen.dart';
import 'admin/screens/announcements_screen.dart';
import 'admin/screens/app_activity_screen.dart';
import 'admin/screens/designs_screen.dart';
import 'admin/screens/feedback_screen.dart';
import 'admin/screens/generations_screen.dart';
import 'admin/screens/ikea_cache_screen.dart';
import 'admin/screens/styles_screen.dart';
import 'admin/screens/overview_screen.dart';
import 'admin/screens/sign_in_screen.dart';
import 'admin/screens/support_screen.dart';
import 'admin/screens/system_screen.dart';
import 'admin/screens/payments_screen.dart';
import 'admin/screens/settings_screen.dart';
import 'admin/screens/usage_screen.dart';
import 'admin/screens/users_screen.dart';
import 'admin/widgets/admin_shell.dart';
import 'utils/theme.dart';

/// Entry point of the admin console (admin.forgeroom.naabel.com):
/// flutter build web -t lib/admin_main.dart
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
  final session = AdminSession();
  await session.load();
  runApp(AdminApp(session: session));
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.session, this.client});

  final AdminSession session;

  /// Injected in tests; a real client otherwise.
  final http.Client? client;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: session),
        Provider(create: (_) => AdminApi(session, client: client)),
      ],
      child: MaterialApp(
        title: 'ForgeRoom Admin',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: Consumer<AdminSession>(
          builder: (_, s, __) => s.signedIn ? const AdminHome() : const SignInScreen(),
        ),
      ),
    );
  }
}

/// The signed-in console: the shell plus the selected section's screen.
class AdminHome extends StatefulWidget {
  const AdminHome({super.key});

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  AdminSection _section = AdminSection.overview;
  Map<AdminSection, String> _badges = const {};

  bool _feedbackDesignTab = false;
  bool _newAnnouncement = false;
  ({String id, String name})? _activityUser;
  String? _focusUserId;

  void _go(AdminSection s) => setState(() {
        _section = s;
        _feedbackDesignTab = false;
        _newAnnouncement = false;
        _activityUser = null;
        _focusUserId = null;
      });

  void _openActivityFor(String id, String name) => setState(() {
        _activityUser = (id: id, name: name);
        _section = AdminSection.appActivity;
      });

  void _openUser(String id) => setState(() {
        _focusUserId = id;
        _section = AdminSection.users;
      });

  void _openDesignRatings() => setState(() {
        _section = AdminSection.feedback;
        _feedbackDesignTab = true;
      });

  void _openNewAnnouncement() => setState(() {
        _section = AdminSection.announcements;
        _newAnnouncement = true;
      });

  /// Open feedback and support items as counts on Feedback and Support; a
  /// system alert as "!" on API usage.
  void _setBadges(List<Map<String, dynamic>> attention) {
    final feedback = attention.where((a) => a['kind'] == 'feedback').length;
    final support = attention.where((a) => a['kind'] == 'support').length;
    final alert = attention.any((a) => a['kind'] == 'system' && a['level'] != 'info' && a['key'] != 'paused');
    setState(() => _badges = {
          if (feedback > 0) AdminSection.feedback: '$feedback',
          if (support > 0) AdminSection.support: '$support',
          if (alert) AdminSection.usage: '!',
        });
  }

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      section: _section,
      onSelect: _go,
      badges: _badges,
      child: KeyedSubtree(key: ValueKey((_section, _activityUser, _focusUserId)), child: _screen(_section)),
    );
  }

  Widget _screen(AdminSection s) => switch (s) {
        AdminSection.overview => OverviewScreen(
            onNavigate: _go,
            onAttention: _setBadges,
            onOpenDesignRatings: _openDesignRatings,
            onNewAnnouncement: _openNewAnnouncement),
        AdminSection.appActivity =>
          AppActivityScreen(userId: _activityUser?.id, userName: _activityUser?.name, onOpenUser: _openUser),
        AdminSection.users => UsersScreen(focusUserId: _focusUserId, onSeeActivity: _openActivityFor),
        AdminSection.designs => const DesignsScreen(),
        AdminSection.styles => const StylesScreen(),
        AdminSection.announcements => AnnouncementsScreen(startNew: _newAnnouncement),
        AdminSection.feedback => FeedbackScreen(designTab: _feedbackDesignTab),
        AdminSection.support => const SupportScreen(),
        AdminSection.usage => const UsageScreen(),
        AdminSection.ikeaCache => const IkeaCacheScreen(),
        AdminSection.generations => const GenerationsScreen(),
        AdminSection.settings => const SettingsScreen(),
        AdminSection.payments => const PaymentsScreen(),
        AdminSection.system => const SystemScreen(),
        AdminSection.activity => const ActivityScreen(),
        AdminSection.admins => const AdminsScreen(),
      };
}
