import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_notifier.dart';
import '../services/auth_service.dart';
import '../utils/theme.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/forge_button.dart';

enum _Step { email, otp, password, done }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});
  final String? initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail ?? '');
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final List<TextEditingController> _otpControllers = List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocus = List.generate(6, (_) => FocusNode());

  final _emailFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  _Step _step = _Step.email;
  bool _busy = false;
  bool _showPassword = false;
  bool _showConfirm = false;
  String? _error;
  int _resendIn = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final f in _otpFocus) {
      f.dispose();
    }
    _resendTimer?.cancel();
    super.dispose();
  }

  String get _otpCode => _otpControllers.map((c) => c.text).join();

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendIn = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _resendIn -= 1);
      if (_resendIn <= 0) t.cancel();
    });
  }

  Future<void> _requestOtp({bool isResend = false}) async {
    if (!isResend && !(_emailFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthNotifier>().requestPasswordOtp(email: _email.text.trim());
      if (!mounted) return;
      for (final c in _otpControllers) {
        c.clear();
      }
      setState(() => _step = _Step.otp);
      _startResendCooldown();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _otpFocus.first.requestFocus();
      });
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Could not send the verification code.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (_otpCode.length != 6) {
      setState(() => _error = 'Enter all 6 digits');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthNotifier>().verifyPasswordOtp(email: _email.text.trim(), code: _otpCode);
      if (!mounted) return;
      setState(() => _step = _Step.password);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Code verification failed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitNewPassword() async {
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthNotifier>().resetPassword(
            email: _email.text.trim(),
            code: _otpCode,
            password: _password.text,
          );
      if (!mounted) return;
      setState(() => _step = _Step.done);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Password reset failed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() {
    if (_step == _Step.email || _step == _Step.done) {
      Navigator.maybePop(context);
      return;
    }
    setState(() {
      _error = null;
      _step = _step == _Step.otp ? _Step.email : _Step.otp;
    });
  }

  String get _title => switch (_step) {
        _Step.email => 'Reset your password',
        _Step.otp => 'Check your email',
        _Step.password => 'Set a new password',
        _Step.done => 'Password updated',
      };

  String get _subtitle => switch (_step) {
        _Step.email => "Enter your account's email and we'll send you a 6-digit code.",
        _Step.otp => 'We sent a 6-digit code to ${_email.text.trim()}.',
        _Step.password => "Choose a strong password you haven't used before.",
        _Step.done => 'You can now log in with your new password.',
      };

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: _title,
      subtitle: _subtitle,
      onBack: _back,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_step != _Step.done) ...[
            _StepProgress(index: _step.index),
            const SizedBox(height: ForgeSpace.xl),
          ],
          AnimatedSwitcher(
            duration: ForgeMotion.base,
            switchInCurve: ForgeMotion.easeOut,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween(begin: const Offset(0.04, 0), end: Offset.zero).animate(anim),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey(_step), child: _body()),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            ErrorNote(_error!),
          ],
        ],
      ),
    );
  }

  Widget _body() => switch (_step) {
        _Step.email => Form(
            key: _emailFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthField(
                  label: 'Email',
                  controller: _email,
                  hint: 'name@example.com',
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _busy ? null : _requestOtp(),
                  validator: validateEmail,
                ),
                const SizedBox(height: 28),
                ForgeButton(label: 'Send code', loading: _busy, onPressed: _requestOtp),
              ],
            ),
          ),
        _Step.otp => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Verification code', style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: ForgeSpace.sm),
              Row(
                children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i > 0) SizedBox(width: i == 3 ? 14 : 8),
                    Expanded(
                      child: _OtpBox(
                        index: i,
                        controller: _otpControllers[i],
                        focusNode: _otpFocus[i],
                        onChanged: (v) {
                          if (v.length == 1 && i < 5) {
                            _otpFocus[i + 1].requestFocus();
                          } else if (v.isEmpty && i > 0) {
                            _otpFocus[i - 1].requestFocus();
                          }
                          if (_otpCode.length == 6) FocusScope.of(context).unfocus();
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 28),
              ForgeButton(label: 'Verify code', loading: _busy, onPressed: _verifyOtp),
              const SizedBox(height: ForgeSpace.sm),
              Center(
                child: _resendIn > 0
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'Resend code in ${_resendIn}s',
                          style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft, fontFeatures: ForgeType.tabular),
                        ),
                      )
                    : TextButton(
                        onPressed: _busy ? null : () => _requestOtp(isResend: true),
                        child: const Text('Resend code'),
                      ),
              ),
            ],
          ),
        _Step.password => Form(
            key: _passwordFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuthField(
                  label: 'New password',
                  controller: _password,
                  obscure: !_showPassword,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.next,
                  suffix: PasswordToggle(visible: _showPassword, onTap: () => setState(() => _showPassword = !_showPassword)),
                  validator: validateStrongPassword,
                ),
                const SizedBox(height: 20),
                AuthField(
                  label: 'Confirm new password',
                  controller: _confirm,
                  obscure: !_showConfirm,
                  autofillHints: const [AutofillHints.newPassword],
                  textInputAction: TextInputAction.done,
                  suffix: PasswordToggle(visible: _showConfirm, onTap: () => setState(() => _showConfirm = !_showConfirm)),
                  validator: (v) {
                    if ((v ?? '').isEmpty) return 'Re-enter your new password';
                    if (v != _password.text) return 'Passwords do not match';
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                ForgeButton(label: 'Reset password', loading: _busy, onPressed: _submitNewPassword),
              ],
            ),
          ),
        _Step.done => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(ForgeSpace.lg),
                decoration: BoxDecoration(color: ForgeColors.greenTint, borderRadius: BorderRadius.circular(ForgeRadius.card)),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: ForgeColors.green, size: 24),
                    const SizedBox(width: ForgeSpace.md),
                    Expanded(
                      child: Text(
                        'Your password for ${_email.text.trim()} has been changed.',
                        style: ForgeType.ui(fontSize: 15, height: 1.4, color: ForgeColors.greenDeep),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              ForgeButton(label: 'Back to log in', onPressed: () => Navigator.of(context).pop()),
            ],
          ),
      };
}

/// Three-segment progress for email → code → new password.
class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.index});
  final int index;

  static const _labels = ['Email', 'Code', 'New password'];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${index + 1} of 3: ${_labels[index]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: ForgeMotion.base,
                    curve: ForgeMotion.easeOut,
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= index ? ForgeColors.ink : ForgeColors.line,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _labels[i],
                    style: ForgeType.ui(
                      fontSize: 12.5,
                      fontWeight: i == index ? FontWeight.w700 : FontWeight.w500,
                      color: i <= index ? ForgeColors.ink : ForgeColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OtpBox extends StatelessWidget {
  const _OtpBox({required this.index, required this.controller, required this.focusNode, required this.onChanged});
  final int index;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final filled = controller.text.isNotEmpty;
    return SizedBox(
      height: 58,
      child: Semantics(
        label: 'Digit ${index + 1} of 6',
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 1,
          autofillHints: index == 0 ? const [AutofillHints.oneTimeCode] : null,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: ForgeType.ui(fontSize: 24, fontWeight: FontWeight.w700, color: ForgeColors.ink, fontFeatures: ForgeType.tabular),
          decoration: InputDecoration(
            counterText: '',
            contentPadding: EdgeInsets.zero,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(ForgeRadius.control),
              borderSide: BorderSide(color: filled ? ForgeColors.ink : ForgeColors.line, width: filled ? 1.5 : 1),
            ),
          ),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
