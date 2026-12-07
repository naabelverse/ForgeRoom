import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_notifier.dart';
import '../services/auth_service.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/forge_button.dart';
import '../widgets/legal_content.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _agreedToTerms = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  void _goHome() => Navigator.pushAndRemoveUntil(
        context,
        ForgeAnimations.fadeThrough(const HomeScreen()),
        (_) => false,
      );

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (!_agreedToTerms) {
      setState(() => _error = 'Please agree to the Terms of Service and Privacy Policy.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthNotifier>().register(
            name: _name.text.trim(),
            email: _email.text.trim(),
            password: _password.text,
          );
      if (!mounted) return;
      _goHome();
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Sign up failed. Please try again.');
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
      final account = await googleSignIn.signIn();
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
      _goHome();
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Google sign-in failed. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleToggleTerms(bool? v) async {
    if (v == true) {
      final accepted = await _openTermsDialog(LegalSection.terms);
      if (!mounted) return;
      if (!accepted) setState(() => _agreedToTerms = false);
    } else {
      setState(() => _agreedToTerms = false);
    }
  }

  Future<bool> _openTermsDialog(LegalSection focus) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TermsDialog(focus: focus),
    );
    final accepted = result == true;
    if (accepted && mounted) {
      setState(() {
        _agreedToTerms = true;
        _error = null; // "Please agree to the Terms…" (run 13 aminah)
      });
    }
    return accepted;
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      // AR (runs 10-22, 360x780 web): no subtitle and 14 dp gaps, so Create
      // account shows whole without scrolling.
      title: 'Create your account',
      child: Form(
        key: _form,
        // AV: an error about the last tap goes once the user edits the form.
        onChanged: () {
          if (_error != null) setState(() => _error = null);
        },
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthField(
                label: 'Full name',
                controller: _name,
                hint: 'Jane Doe',
                keyboardType: TextInputType.name,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                inputFormatters: nameInputFormatters,
                validator: validateFullName,
              ),
              const SizedBox(height: 14),
              AuthField(
                label: 'Email',
                controller: _email,
                hint: 'name@example.com',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                textInputAction: TextInputAction.next,
                validator: validateEmail,
              ),
              const SizedBox(height: 14),
              AuthField(
                label: 'Password',
                controller: _password,
                obscure: !_showPassword,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.next,
                suffix: PasswordToggle(visible: _showPassword, onTap: () => setState(() => _showPassword = !_showPassword)),
                validator: validateStrongPassword,
              ),
              const SizedBox(height: ForgeSpace.sm),
              Text(
                '8+ characters: A–Z, a–z, 0–9 and a symbol.',
                style: ForgeType.ui(fontSize: 13, height: 1.4, color: ForgeColors.inkSoft),
              ),
              const SizedBox(height: 14),
              AuthField(
                label: 'Confirm password',
                controller: _confirmPassword,
                obscure: !_showConfirmPassword,
                autofillHints: const [AutofillHints.newPassword],
                textInputAction: TextInputAction.done,
                suffix: PasswordToggle(
                  visible: _showConfirmPassword,
                  onTap: () => setState(() => _showConfirmPassword = !_showConfirmPassword),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Please confirm your password';
                  if (v != _password.text) return 'Passwords do not match';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              _TermsCheckbox(
                checked: _agreedToTerms,
                onChanged: _handleToggleTerms,
                onTapTerms: () => _openTermsDialog(LegalSection.terms),
                onTapPrivacy: () => _openTermsDialog(LegalSection.privacy),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                ErrorNote(_error!),
              ],
              const SizedBox(height: 20),
              ForgeButton(label: 'Create account', loading: _busy, onPressed: _submit),
              const SizedBox(height: 20),
              const OrDivider(),
              const SizedBox(height: 20),
              GoogleButton(onPressed: _busy ? null : _signInWithGoogle),
              const SizedBox(height: 10),
              const GoogleTermsNote(),
              const SizedBox(height: 20),
              AuthSwitchLink(
                prompt: 'Already have an account?',
                action: 'Log in',
                onTap: () => Navigator.pushReplacement(context, ForgeAnimations.fadeThrough(const LoginScreen())),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TermsCheckbox extends StatelessWidget {
  const _TermsCheckbox({
    required this.checked,
    required this.onChanged,
    required this.onTapTerms,
    required this.onTapPrivacy,
  });

  final bool checked;
  final ValueChanged<bool?> onChanged;
  final VoidCallback onTapTerms;
  final VoidCallback onTapPrivacy;

  @override
  Widget build(BuildContext context) {
    final link = ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.green, decoration: TextDecoration.underline, decorationColor: ForgeColors.green);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 24,
          height: 24,
          // Run 26, farid 04: the checkbox had no name for screen readers.
          child: MergeSemantics(
            child: Semantics(
              label: 'I agree to the Terms of Service and Privacy Policy',
              child: Checkbox(value: checked, onChanged: onChanged, materialTapTargetSize: MaterialTapTargetSize.padded),
            ),
          ),
        ),
        const SizedBox(width: ForgeSpace.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: RichText(
              text: TextSpan(
                style: ForgeType.ui(fontSize: 14, height: 1.45, color: ForgeColors.inkSoft),
                children: [
                  const TextSpan(text: 'I agree to the '),
                  TextSpan(text: 'Terms of Service', style: link, recognizer: TapGestureRecognizer()..onTap = onTapTerms),
                  const TextSpan(text: ' and '),
                  TextSpan(text: 'Privacy Policy', style: link, recognizer: TapGestureRecognizer()..onTap = onTapPrivacy),
                  const TextSpan(text: '.'),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Read-through-then-agree dialog: the agree button unlocks only after the
/// reader reaches the bottom and ticks the acknowledgement.
class _TermsDialog extends StatefulWidget {
  const _TermsDialog({required this.focus});
  final LegalSection focus;

  @override
  State<_TermsDialog> createState() => _TermsDialogState();
}

class _TermsDialogState extends State<_TermsDialog> {
  final _scroll = ScrollController();
  final _termsKey = GlobalKey();
  final _privacyKey = GlobalKey();
  bool _reachedBottom = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key = widget.focus == LegalSection.privacy ? _privacyKey : _termsKey;
      final ctx = key.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, duration: ForgeMotion.base, curve: ForgeMotion.easeOut, alignment: 0.0);
      }
    });
  }

  void _onScroll() {
    if (_reachedBottom) return;
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 8) {
      setState(() => _reachedBottom = true);
    }
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  // Runs 8 and 9: a second "I have read" tick here asked for consent twice
  // (the form checkbox opens this dialog). Reaching the end is enough.
  bool get _canAgree => _reachedBottom;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final maxWidth = size.width > 560 ? 520.0 : size.width - 32;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Terms and privacy', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text('Read both sections, then confirm below.', style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft)),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                  child: LegalContent(termsKey: _termsKey, privacyKey: _privacyKey),
                ),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedSwitcher(
                    duration: ForgeMotion.fast,
                    child: _reachedBottom
                        ? Row(
                            key: const ValueKey('done'),
                            children: [
                              const Icon(Icons.check, size: 18, color: ForgeColors.olive),
                              const SizedBox(width: ForgeSpace.sm),
                              Expanded(
                                child: Text('Tap I agree to accept both.', style: ForgeType.ui(fontSize: 14, color: ForgeColors.ink)),
                              ),
                            ],
                          )
                        // Wrap: on narrow or x1.3 screens the button drops under the hint, flush left.
                        // Full width so AnimatedSwitcher keeps it left like the 'done' row (it centred at 1024).
                        : SizedBox(
                            key: const ValueKey('hint'),
                            width: double.infinity,
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: ForgeSpace.md,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.south, size: 18, color: ForgeColors.inkSoft),
                                    const SizedBox(width: ForgeSpace.sm),
                                    Flexible(
                                      child: Text('Scroll to the end to continue.', style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft)),
                                    ),
                                  ],
                                ),
                                // Testers found the full scroll long: jump there; _onScroll unlocks I agree.
                                TextButton(
                                  onPressed: () => _scroll.animateTo(_scroll.position.maxScrollExtent, duration: ForgeMotion.base, curve: ForgeMotion.easeOut),
                                  style: TextButton.styleFrom(
                                      foregroundColor: ForgeColors.clay,
                                      minimumSize: const Size(44, 44),
                                      padding: EdgeInsets.zero,
                                      alignment: Alignment.centerLeft),
                                  child: const Text('Skip to end'),
                                ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: ForgeButton(label: 'Decline', style: ForgeButtonStyle.outline, onPressed: () => Navigator.of(context).pop(false)),
                      ),
                      const SizedBox(width: ForgeSpace.md),
                      Expanded(
                        child: ForgeButton(label: 'I agree', onPressed: _canAgree ? () => Navigator.of(context).pop(true) : null),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
