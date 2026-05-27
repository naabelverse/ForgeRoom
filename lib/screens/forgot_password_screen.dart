import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../services/auth_service.dart';
import '../utils/theme.dart';

enum _Step { email, otp, password, done }

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});
  final String? initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _email =
      TextEditingController(text: widget.initialEmail ?? '');
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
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
    if (!isResend && !(_emailFormKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context
          .read<AuthNotifier>()
          .requestPasswordOtp(email: _email.text.trim());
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
      await context.read<AuthNotifier>().verifyPasswordOtp(
            email: _email.text.trim(),
            code: _otpCode,
          );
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
    setState(() {
      _error = null;
      if (_step == _Step.otp) {
        _step = _Step.email;
      } else if (_step == _Step.password) {
        _step = _Step.otp;
      }
    });
  }

  String get _stepTitle {
    switch (_step) {
      case _Step.email:
        return 'Reset password.';
      case _Step.otp:
        return 'Check your email.';
      case _Step.password:
        return 'Set a new password.';
      case _Step.done:
        return 'All set.';
    }
  }

  String get _stepSubtitle {
    switch (_step) {
      case _Step.email:
        return "We'll send a 6-digit code to your email.";
      case _Step.otp:
        return 'Enter the 6-digit code we just sent.';
      case _Step.password:
        return 'Choose a strong password you haven\'t used before.';
      case _Step.done:
        return 'Your password has been updated.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final heroHeight = (size.height * 0.36).clamp(220.0, 320.0);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: size.height),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: heroHeight - 28,
                child: OverflowBox(
                  minHeight: 0,
                  maxHeight: heroHeight,
                  alignment: Alignment.topCenter,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        'https://plus.unsplash.com/premium_photo-1661963215010-501baaf8c3d1?fm=jpg&q=85&w=1600&auto=format&fit=crop',
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        errorBuilder: (_, __, ___) =>
                            Container(color: ForgeColors.forgeBlack),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.55),
                              Colors.black.withValues(alpha: 0.20),
                              Colors.black.withValues(alpha: 0.55),
                              Colors.black.withValues(alpha: 0.85),
                            ],
                            stops: const [0.0, 0.40, 0.70, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 12,
                        left: 8,
                        child: SafeArea(
                          child: IconButton(
                            icon: const Icon(
                              Icons.arrow_back_ios_new,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: () {
                              if (_step == _Step.email ||
                                  _step == _Step.done) {
                                Navigator.maybePop(context);
                              } else {
                                _back();
                              }
                            },
                          ),
                        ),
                      ),
                      Positioned(
                        left: 28,
                        right: 28,
                        bottom: 60,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          layoutBuilder: (currentChild, previousChildren) {
                            return Stack(
                              alignment: Alignment.centerLeft,
                              children: <Widget>[
                                ...previousChildren,
                                if (currentChild != null) currentChild,
                              ],
                            );
                          },
                          child: Column(
                            key: ValueKey(_step),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _stepTitle,
                                style: GoogleFonts.playfairDisplay(
                                  color: Colors.white,
                                  fontSize: 36,
                                  fontWeight: FontWeight.w600,
                                  height: 1.05,
                                  letterSpacing: -0.3,
                                  shadows: [
                                    Shadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.55),
                                      blurRadius: 14,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _stepSubtitle,
                                style: GoogleFonts.fraunces(
                                  color: ForgeColors.forgeCream
                                      .withValues(alpha: 0.92),
                                  fontSize: 13.5,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w400,
                                  letterSpacing: 0.1,
                                  shadows: [
                                    Shadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.55),
                                      blurRadius: 10,
                                      offset: const Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                constraints: BoxConstraints(
                  minHeight: size.height - heroHeight + 28,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 24,
                      offset: Offset(0, -6),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _StepHeader(step: _step),
                      const SizedBox(height: 22),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        transitionBuilder: (child, anim) {
                          final offset = Tween<Offset>(
                            begin: const Offset(0.08, 0),
                            end: Offset.zero,
                          ).animate(CurvedAnimation(
                              parent: anim, curve: Curves.easeOutCubic));
                          return FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                                position: offset, child: child),
                          );
                        },
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: _buildStepBody(),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 14),
                        _ErrorBox(message: _error!),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody() {
    switch (_step) {
      case _Step.email:
        return _buildEmailStep();
      case _Step.otp:
        return _buildOtpStep();
      case _Step.password:
        return _buildPasswordStep();
      case _Step.done:
        return _buildDoneStep();
    }
  }

  Widget _buildEmailStep() {
    return Form(
      key: _emailFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FieldLabel(label: 'Email Address'),
          const SizedBox(height: 8),
          _StyledField(
            controller: _email,
            hint: 'name@example.com',
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icons.mail_outline,
            validator: _validateEmail,
          ),
          const SizedBox(height: 12),
          const _HelperHint(
            icon: Icons.shield_outlined,
            text:
                "Enter the email tied to your ForgeRoom account. We'll only use it to send your verification code.",
          ),
          const SizedBox(height: 24),
          _AmberButton(
            label: 'Send Verification Code',
            leadingIcon: Icons.send_rounded,
            busy: _busy,
            onTap: _requestOtp,
          ),
        ],
      ),
    );
  }

  Widget _buildOtpStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            _email.text.trim(),
            style: GoogleFonts.jetBrainsMono(
              color: ForgeColors.forgeBlack,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (i) => _OtpBox(
                controller: _otpControllers[i],
                focusNode: _otpFocus[i],
                onChanged: (v) {
                  if (v.length == 1 && i < 5) {
                    _otpFocus[i + 1].requestFocus();
                  } else if (v.isEmpty && i > 0) {
                    _otpFocus[i - 1].requestFocus();
                  }
                  if (_otpCode.length == 6) {
                    FocusScope.of(context).unfocus();
                  }
                  setState(() {});
                },
              )),
        ),
        const SizedBox(height: 22),
        _AmberButton(
          label: 'Verify Code',
          busy: _busy,
          onTap: _verifyOtp,
        ),
        const SizedBox(height: 14),
        Center(
          child: _resendIn > 0
              ? Text(
                  'Resend code in ${_resendIn}s',
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeSlate,
                    fontSize: 13,
                  ),
                )
              : GestureDetector(
                  onTap: _busy ? null : () => _requestOtp(isResend: true),
                  child: Text(
                    'Resend code',
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeAmber,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildPasswordStep() {
    return Form(
      key: _passwordFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FieldLabel(label: 'New Password'),
          const SizedBox(height: 8),
          _StyledField(
            controller: _password,
            hint: '••••••••',
            obscure: !_showPassword,
            prefixIcon: Icons.lock_outline,
            suffix: GestureDetector(
              onTap: () =>
                  setState(() => _showPassword = !_showPassword),
              child: Icon(
                _showPassword ? Icons.visibility_off : Icons.visibility,
                size: 20,
                color: ForgeColors.forgeSlate,
              ),
            ),
            validator: _validateStrongPassword,
          ),
          const SizedBox(height: 18),
          const _FieldLabel(label: 'Confirm New Password'),
          const SizedBox(height: 8),
          _StyledField(
            controller: _confirm,
            hint: '••••••••',
            obscure: !_showConfirm,
            prefixIcon: Icons.lock_outline,
            suffix: GestureDetector(
              onTap: () => setState(() => _showConfirm = !_showConfirm),
              child: Icon(
                _showConfirm ? Icons.visibility_off : Icons.visibility,
                size: 20,
                color: ForgeColors.forgeSlate,
              ),
            ),
            validator: (v) {
              if ((v ?? '').isEmpty) return 'Re-enter your new password';
              if (v != _password.text) return 'Passwords do not match';
              return null;
            },
          ),
          const SizedBox(height: 22),
          _AmberButton(
            label: 'Reset Password',
            busy: _busy,
            onTap: _submitNewPassword,
          ),
        ],
      ),
    );
  }

  Widget _buildDoneStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE0A45F),
                  ForgeColors.forgeAmber,
                  ForgeColors.forgeRust,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: ForgeColors.forgeAmber.withValues(alpha: 0.45),
                  blurRadius: 22,
                  spreadRadius: 1,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Password updated',
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'You can now sign in with your new password.',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(height: 28),
        _AmberButton(
          label: 'Back to Login',
          busy: false,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

String? _validateEmail(String? v) {
  final value = v?.trim() ?? '';
  if (value.isEmpty) return 'Enter your email';
  final ok = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  ).hasMatch(value);
  return ok ? null : 'Enter a valid email';
}

String? _validateStrongPassword(String? v) {
  final value = v ?? '';
  if (value.isEmpty) return 'Enter a password';
  if (value.length < 8) return 'At least 8 characters';
  if (!RegExp(r'[A-Z]').hasMatch(value)) return 'Add an uppercase letter';
  if (!RegExp(r'[a-z]').hasMatch(value)) return 'Add a lowercase letter';
  if (!RegExp(r'\d').hasMatch(value)) return 'Add a number';
  if (!RegExp(r'[^A-Za-z0-9]').hasMatch(value)) {
    return 'Add a special character';
  }
  return null;
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.step});
  final _Step step;

  @override
  Widget build(BuildContext context) {
    final activeIndex = switch (step) {
      _Step.email => 0,
      _Step.otp => 1,
      _Step.password => 2,
      _Step.done => 2,
    };
    final label = switch (step) {
      _Step.email => 'Your email',
      _Step.otp => 'Verify code',
      _Step.password => 'New password',
      _Step.done => 'All done',
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: ForgeColors.forgeAmber.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.35),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Step ${activeIndex + 1} of 3',
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeRust,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                width: 3,
                height: 3,
                decoration: const BoxDecoration(
                  color: ForgeColors.forgeRust,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeBlack,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final active = i <= activeIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(left: 4),
              width: active ? 22 : 8,
              height: 6,
              decoration: BoxDecoration(
                color: active
                    ? ForgeColors.forgeAmber
                    : ForgeColors.forgeBorder.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _HelperHint extends StatelessWidget {
  const _HelperHint({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ForgeColors.forgeAmber.withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: ForgeColors.forgeBlack.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 16,
              color: ForgeColors.forgeRust,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                color: ForgeColors.forgeSlate,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _OtpBox extends StatelessWidget {
  const _OtpBox({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final filled = controller.text.isNotEmpty;
    return SizedBox(
      width: 46,
      height: 56,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 1,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: GoogleFonts.jetBrainsMono(
          color: ForgeColors.forgeBlack,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: const Color(0xFFFAF0E6),
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: filled
                  ? ForgeColors.forgeAmber.withValues(alpha: 0.8)
                  : ForgeColors.forgeBorder.withValues(alpha: 0.6),
              width: filled ? 1.4 : 1.0,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: ForgeColors.forgeAmber,
              width: 1.6,
            ),
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ForgeColors.forgeError.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: ForgeColors.forgeError.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline,
            size: 18,
            color: ForgeColors.forgeError,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.inter(
                color: ForgeColors.forgeError,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: GoogleFonts.inter(
        color: ForgeColors.forgeBlack,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );
  }
}

class _StyledField extends StatelessWidget {
  const _StyledField({
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.keyboardType,
    this.prefixIcon,
    this.suffix,
    this.validator,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      style: GoogleFonts.jetBrainsMono(
        color: ForgeColors.forgeBlack,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.jetBrainsMono(
          color: ForgeColors.forgeSlate.withValues(alpha: 0.55),
          fontSize: 14,
        ),
        prefixIcon: prefixIcon != null
            ? Padding(
                padding: const EdgeInsets.only(left: 14, right: 10),
                child: Icon(
                  prefixIcon,
                  size: 18,
                  color: ForgeColors.forgeRust.withValues(alpha: 0.75),
                ),
              )
            : null,
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: suffix == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 14),
                child: suffix,
              ),
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: true,
        fillColor: const Color(0xFFFAF0E6),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: ForgeColors.forgeBorder.withValues(alpha: 0.5),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: ForgeColors.forgeBorder.withValues(alpha: 0.5),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: ForgeColors.forgeAmber,
            width: 1.6,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: ForgeColors.forgeError,
            width: 1.2,
          ),
        ),
      ),
    );
  }
}

class _AmberButton extends StatefulWidget {
  const _AmberButton({
    required this.label,
    required this.busy,
    required this.onTap,
    this.leadingIcon,
  });
  final String label;
  final bool busy;
  final VoidCallback onTap;
  final IconData? leadingIcon;

  @override
  State<_AmberButton> createState() => _AmberButtonState();
}

class _AmberButtonState extends State<_AmberButton>
    with TickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
  )..repeat();

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.busy ? null : widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: AnimatedBuilder(
          animation: _shimmer,
          builder: (_, __) {
            return Container(
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.35),
                    blurRadius: 22,
                    spreadRadius: 1,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFE0A45F),
                            ForgeColors.forgeAmber,
                            ForgeColors.forgeRust,
                          ],
                          stops: [0.0, 0.5, 1.0],
                        ),
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.center,
                          colors: [
                            Colors.white.withValues(alpha: 0.18),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment(-1.6 + _shimmer.value * 3.2, 0),
                      child: FractionallySizedBox(
                        widthFactor: 0.35,
                        heightFactor: 1.6,
                        child: Transform.rotate(
                          angle: -0.42,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withValues(alpha: 0.22),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: widget.busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.leadingIcon != null) ...[
                                  Icon(
                                    widget.leadingIcon,
                                    color: ForgeColors.forgeCream,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 10),
                                ],
                                Text(
                                  widget.label,
                                  style: GoogleFonts.inter(
                                    color: ForgeColors.forgeCream,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

