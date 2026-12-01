import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';

import '../providers/auth_notifier.dart';
import '../services/auth_service.dart';
import '../utils/forge_animations.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/forge_button.dart';
import 'forgot_password_screen.dart';
import 'home_screen.dart';
import 'register_screen.dart';

final GoogleSignIn _googleSignIn = GoogleSignIn(
  scopes: const ['email', 'profile', 'openid'],
);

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
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthNotifier>().login(_email.text.trim(), _password.text);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context, ForgeAnimations.fadeThrough(const HomeScreen()), (_) => false);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Login failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if ((idToken == null || idToken.isEmpty) && (accessToken == null || accessToken.isEmpty)) {
        throw AuthException('Google did not return a credential.');
      }
      if (!mounted) return;
      await context.read<AuthNotifier>().loginWithGoogle(idToken: idToken, accessToken: accessToken);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(context, ForgeAnimations.fadeThrough(const HomeScreen()), (_) => false);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e, s) {
      // Raw error goes to the console for diagnosis; users get a short message.
      // ignore: avoid_print
      print('[google_sign_in] error: $e\n$s');
      setState(() => _error = 'Google sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Welcome back',
      subtitle: 'Log in to pick up your designs where you left them.',
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                label: 'Email',
                controller: _email,
                hint: 'name@example.com',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: validateEmail,
              ),
              const SizedBox(height: 20),
              AuthField(
                label: 'Password',
                controller: _password,
                obscure: !_showPassword,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _busy ? null : _submit(),
                suffix: PasswordToggle(visible: _showPassword, onTap: () => setState(() => _showPassword = !_showPassword)),
                validator: validateStrongPassword,
                labelAction: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(0, 24), padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.padded),
                  onPressed: () => Navigator.push(
                    context,
                    ForgeAnimations.fadeThrough(ForgotPasswordScreen(initialEmail: _email.text.trim())),
                  ),
                  child: const Text('Forgot password?'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                ErrorNote(_error!),
              ],
              const SizedBox(height: 28),
              ForgeButton(label: 'Log in', loading: _busy, onPressed: _submit),
              const SizedBox(height: 20),
              const OrDivider(),
              const SizedBox(height: 20),
              GoogleButton(onPressed: _busy ? null : _signInWithGoogle),
              const SizedBox(height: 10),
              const GoogleTermsNote(),
              const SizedBox(height: 20),
              AuthSwitchLink(
                prompt: 'New to ForgeRoom?',
                action: 'Create an account',
                onTap: () => Navigator.pushReplacement(context, ForgeAnimations.fadeThrough(const RegisterScreen())),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
