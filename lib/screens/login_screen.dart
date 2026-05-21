import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../services/auth_service.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_button.dart';
import '../widgets/forge_text_field.dart';
import 'home_screen.dart';
import 'landing_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() { _busy = true; _error = null; });
    try {
      await context.read<AuthNotifier>().login(_email.text.trim(), _password.text);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        ForgeAnimations.fadeThrough(const HomeScreen()),
      );
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Login failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: ForgeColors.forgeBlack),
          onPressed: () => Navigator.pushReplacement(
            context,
            ForgeAnimations.fadeThrough(const LandingScreen()),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                Image.asset(
                  'assets/logo.png',
                  width: 140,
                  height: 140,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.bolt,
                    color: ForgeColors.forgeAmber,
                    size: 56,
                  ),
                ),
                const SizedBox(height: 12),
                Text('Welcome back', style: Theme.of(context).textTheme.displayLarge),
                const SizedBox(height: 6),
                const Text('Sign in to continue designing your space.',
                    style: TextStyle(color: ForgeColors.forgeSlate)),
                const SizedBox(height: 32),
                ForgeTextField(
                  controller: _email,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                  validator: (v) =>
                      (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 16),
                ForgeTextField(
                  controller: _password,
                  label: 'Password',
                  obscure: true,
                  prefixIcon: Icons.lock_outline,
                  validator: (v) =>
                      (v == null || v.length < 8) ? 'At least 8 characters' : null,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: ForgeColors.forgeError)),
                ],
                const SizedBox(height: 24),
                ForgeButton(label: 'Sign in', onPressed: _submit, loading: _busy),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text("Don't have an account? "),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        ForgeAnimations.fadeThrough(const RegisterScreen()),
                      ),
                      child: const Text('Create one',
                          style: TextStyle(
                              color: ForgeColors.forgeAmber,
                              fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}