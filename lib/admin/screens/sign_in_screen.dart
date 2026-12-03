import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../../widgets/auth_widgets.dart' show PasswordToggle;
import '../admin_api.dart';
import '../admin_session.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/brand_mark.dart';

/// Email + password sign-in. Only admin accounts get past it.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AdminSession>().signIn(_email.text, _password.text);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeColors.chalk,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: 400,
            padding: const EdgeInsets.fromLTRB(32, 32, 32, 28),
            decoration: BoxDecoration(
              color: ForgeColors.paper,
              borderRadius: BorderRadius.circular(ForgeRadius.card),
              border: Border.all(color: ForgeColors.line),
            ),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: BrandMark(stacked: true)),
                  const SizedBox(height: 24),
                  Text('Welcome back',
                      textAlign: TextAlign.center, style: ForgeType.display(fontSize: 28, color: ForgeColors.ink)),
                  const SizedBox(height: 6),
                  Text('Sign in with an admin account.',
                      textAlign: TextAlign.center, style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft)),
                  const SizedBox(height: 24),
                  AdminField(
                    key: const Key('admin-email'),
                    controller: _email,
                    label: 'Email',
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                  ),
                  const SizedBox(height: 14),
                  AdminField(
                    key: const Key('admin-password'),
                    controller: _password,
                    label: 'Password',
                    obscure: !_showPassword,
                    suffix: PasswordToggle(
                      visible: _showPassword,
                      onTap: () => setState(() => _showPassword = !_showPassword),
                    ),
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, textAlign: TextAlign.center, style: ForgeType.ui(fontSize: 13.5, color: AdminTones.criticalFg)),
                  ],
                  const SizedBox(height: 22),
                  PillButton(label: 'Sign in', onPressed: _busy ? null : _submit, busy: _busy, expand: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
