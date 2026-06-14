import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'providers/auth_notifier.dart';
import 'providers/design_flow_provider.dart';
import 'screens/splash_screen.dart';
import 'services/auth_service.dart';
import 'utils/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // .env optional in dev
  }

  // Preload the splash wordmark font so it renders on the first frame
  // (avoids a mid-animation font "snap" on the splash screen).
  try {
    await GoogleFonts.pendingFonts([
      GoogleFonts.cinzel(fontWeight: FontWeight.w700),
    ]).timeout(const Duration(seconds: 2));
  } catch (_) {
    // Falls back to runtime fetch if preload fails/times out.
  }

  final auth = AuthService();
  await auth.loadSession();

  runApp(ForgeRoomApp(auth: auth));
}

class ForgeRoomApp extends StatelessWidget {
  const ForgeRoomApp({super.key, required this.auth});
  final AuthService auth;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthNotifier(auth)),
        ChangeNotifierProvider(create: (_) => DesignFlowProvider(auth: auth)),
      ],
      child: MaterialApp(
        title: 'ForgeRoom',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: const SplashScreen(),
      ),
    );
  }
}