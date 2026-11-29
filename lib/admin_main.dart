import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'admin/admin_api.dart';
import 'admin/admin_session.dart';
import 'admin/screens/sign_in_screen.dart';
import 'admin/widgets/admin_shell.dart';
import 'utils/theme.dart';

/// Entry point of the admin console (admin.forgeroom.naabel.com):
/// flutter build web -t lib/admin_main.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // .env optional in dev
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

  void _go(AdminSection s) => setState(() => _section = s);

  @override
  Widget build(BuildContext context) {
    return AdminShell(
      section: _section,
      onSelect: _go,
      child: KeyedSubtree(key: ValueKey(_section), child: _screen(_section)),
    );
  }

  Widget _screen(AdminSection s) => switch (s) {
        _ => AdminPage(children: [AdminPageHeader(eyebrow: 'ForgeRoom', title: s.label)]),
      };
}
