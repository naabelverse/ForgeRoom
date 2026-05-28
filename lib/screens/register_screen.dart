import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../services/auth_service.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import 'home_screen.dart';

final GoogleSignIn _googleSignIn = GoogleSignIn(
  scopes: const ['email', 'profile', 'openid'],
);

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

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (!_agreedToTerms) {
      setState(() =>
          _error = 'Please agree to the Terms of Service and Privacy Policy.');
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
      Navigator.pushAndRemoveUntil(
        context,
        ForgeAnimations.fadeThrough(const HomeScreen()),
        (_) => false,
      );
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
      final account = await _googleSignIn.signIn();
      if (account == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        throw AuthException('Google did not return a credential.');
      }
      if (!mounted) return;
      await context
          .read<AuthNotifier>()
          .loginWithGoogle(idToken: idToken, accessToken: accessToken);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        ForgeAnimations.fadeThrough(const HomeScreen()),
        (_) => false,
      );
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
      final accepted = await _openTermsDialog(_TermsSection.terms);
      if (!mounted) return;
      if (!accepted) setState(() => _agreedToTerms = false);
    } else {
      setState(() => _agreedToTerms = false);
    }
  }

  Future<bool> _openTermsDialog(_TermsSection focus) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TermsDialog(focus: focus),
    );
    final accepted = result == true;
    if (accepted && mounted) setState(() => _agreedToTerms = true);
    return accepted;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final heroHeight = (size.height * 0.42).clamp(280.0, 400.0);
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
                        'https://images.unsplash.com/photo-1615529162924-f8605388461d?fm=jpg&q=85&w=1600&auto=format&fit=crop',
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
                              Colors.black.withValues(alpha: 0.10),
                              Colors.black.withValues(alpha: 0.55),
                              Colors.black.withValues(alpha: 0.85),
                            ],
                            stops: const [0.0, 0.40, 0.70, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 28,
                        right: 28,
                        bottom: 60,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Create account.',
                              style: GoogleFonts.playfairDisplay(
                                color: Colors.white,
                                fontSize: 36,
                                fontWeight: FontWeight.w600,
                                height: 1.05,
                                letterSpacing: -0.3,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    blurRadius: 14,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Begin your design journey with ForgeRoom.',
                              style: GoogleFonts.fraunces(
                                color: ForgeColors.forgeCream
                                    .withValues(alpha: 0.92),
                                fontSize: 13.5,
                                fontStyle: FontStyle.italic,
                                fontWeight: FontWeight.w400,
                                letterSpacing: 0.1,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    blurRadius: 10,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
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
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
                  child: ForgeAnimations.fadeInUp(
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: Container(
                              width: 44,
                              height: 4,
                              decoration: BoxDecoration(
                                color: ForgeColors.forgeBorder
                                    .withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          _RegisterFormCard(
                            name: _name,
                            email: _email,
                            password: _password,
                            confirmPassword: _confirmPassword,
                            showPassword: _showPassword,
                            showConfirmPassword: _showConfirmPassword,
                            agreedToTerms: _agreedToTerms,
                            busy: _busy,
                            error: _error,
                            onTogglePassword: () =>
                                setState(() => _showPassword = !_showPassword),
                            onToggleConfirmPassword: () => setState(() =>
                                _showConfirmPassword = !_showConfirmPassword),
                            onToggleTerms: (v) => _handleToggleTerms(v),
                            onTapTerms: () =>
                                _openTermsDialog(_TermsSection.terms),
                            onTapPrivacy: () =>
                                _openTermsDialog(_TermsSection.privacy),
                            onSubmit: _submit,
                            onGoogle: _busy ? () {} : _signInWithGoogle,
                            onBackToLogin: () => Navigator.pop(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegisterFormCard extends StatelessWidget {
  const _RegisterFormCard({
    required this.name,
    required this.email,
    required this.password,
    required this.confirmPassword,
    required this.showPassword,
    required this.showConfirmPassword,
    required this.agreedToTerms,
    required this.busy,
    required this.error,
    required this.onTogglePassword,
    required this.onToggleConfirmPassword,
    required this.onToggleTerms,
    required this.onTapTerms,
    required this.onTapPrivacy,
    required this.onSubmit,
    required this.onGoogle,
    required this.onBackToLogin,
  });

  final TextEditingController name;
  final TextEditingController email;
  final TextEditingController password;
  final TextEditingController confirmPassword;
  final bool showPassword;
  final bool showConfirmPassword;
  final bool agreedToTerms;
  final bool busy;
  final String? error;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirmPassword;
  final ValueChanged<bool?> onToggleTerms;
  final VoidCallback onTapTerms;
  final VoidCallback onTapPrivacy;
  final VoidCallback onSubmit;
  final VoidCallback onGoogle;
  final VoidCallback onBackToLogin;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _FieldLabel(label: 'Full Name'),
        const SizedBox(height: 8),
        _StyledField(
          controller: name,
          hint: 'Jane Doe',
          prefixIcon: Icons.person_outline,
          keyboardType: TextInputType.name,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z ]')),
          ],
          validator: (v) {
            final value = v?.trim() ?? '';
            if (value.isEmpty) return 'Enter your name';
            final collapsed = value.replaceAll(RegExp(r' +'), ' ');
            if (!RegExp(r'^[A-Za-z]+( [A-Za-z]+)+$').hasMatch(collapsed)) {
              return 'Enter first and last name, letters only';
            }
            for (final word in collapsed.split(' ')) {
              final first = word[0];
              final rest = word.substring(1);
              if (first != first.toUpperCase() || rest != rest.toLowerCase()) {
                return 'Capitalize each word (e.g. "John Doe")';
              }
            }
            return null;
          },
        ),
        const SizedBox(height: 18),
        const _FieldLabel(label: 'Email Address'),
        const SizedBox(height: 8),
        _StyledField(
          controller: email,
          hint: 'name@example.com',
          keyboardType: TextInputType.emailAddress,
          prefixIcon: Icons.mail_outline,
          validator: (v) {
            final value = v?.trim() ?? '';
            if (value.isEmpty) return 'Enter your email';
            final ok = RegExp(
              r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
            ).hasMatch(value);
            return ok ? null : 'Enter a valid email (e.g. name@example.com)';
          },
        ),
        const SizedBox(height: 18),
        const _FieldLabel(label: 'Password'),
        const SizedBox(height: 8),
        _StyledField(
          controller: password,
          hint: '••••••••',
          obscure: !showPassword,
          prefixIcon: Icons.lock_outline,
          suffix: GestureDetector(
            onTap: onTogglePassword,
            child: Icon(
              showPassword ? Icons.visibility_off : Icons.visibility,
              size: 20,
              color: ForgeColors.forgeSlate,
            ),
          ),
          validator: _validateStrongPassword,
        ),
        const SizedBox(height: 18),
        const _FieldLabel(label: 'Confirm Password'),
        const SizedBox(height: 8),
        _StyledField(
          controller: confirmPassword,
          hint: '••••••••',
          obscure: !showConfirmPassword,
          prefixIcon: Icons.lock_outline,
          suffix: GestureDetector(
            onTap: onToggleConfirmPassword,
            child: Icon(
              showConfirmPassword ? Icons.visibility_off : Icons.visibility,
              size: 20,
              color: ForgeColors.forgeSlate,
            ),
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return 'Please confirm your password';
            if (v != password.text) return 'Passwords do not match';
            return null;
          },
        ),
        const SizedBox(height: 16),
        _TermsCheckbox(
          checked: agreedToTerms,
          onChanged: onToggleTerms,
          onTapTerms: onTapTerms,
          onTapPrivacy: onTapPrivacy,
        ),
        if (error != null) ...[
          const SizedBox(height: 14),
          Container(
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
                    error!,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeError,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 22),
        _AmberCtaButton(label: 'Create Account', busy: busy, onTap: onSubmit),
        const SizedBox(height: 22),
        const _OrDivider(),
        const SizedBox(height: 18),
        _GoogleButton(onTap: onGoogle),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Already have an account? ',
              style: GoogleFonts.inter(
                color: ForgeColors.forgeSlate,
                fontSize: 13,
              ),
            ),
            GestureDetector(
              onTap: onBackToLogin,
              child: Text(
                'Sign In',
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeAmber,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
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
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      validator: validator,
      inputFormatters: inputFormatters,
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

class _AmberCtaButton extends StatefulWidget {
  const _AmberCtaButton({
    required this.label,
    required this.busy,
    required this.onTap,
  });
  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  State<_AmberCtaButton> createState() => _AmberCtaButtonState();
}

class _AmberCtaButtonState extends State<_AmberCtaButton>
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
                          ? const _AmberButtonLoader()
                          : Text(
                              widget.label,
                              style: GoogleFonts.inter(
                                color: ForgeColors.forgeCream,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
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

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  ForgeColors.forgeBorder.withValues(alpha: 0.9),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.diamond_outlined,
                size: 10,
                color: ForgeColors.forgeAmber.withValues(alpha: 0.75),
              ),
              const SizedBox(width: 8),
              Text(
                'OR SIGN UP WITH',
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeSlate,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.diamond_outlined,
                size: 10,
                color: ForgeColors.forgeAmber.withValues(alpha: 0.75),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ForgeColors.forgeBorder.withValues(alpha: 0.9),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 22,
          height: 22,
          child: Checkbox(
            value: checked,
            onChanged: onChanged,
            activeColor: ForgeColors.forgeAmber,
            checkColor: Colors.white,
            side: const BorderSide(
              color: ForgeColors.forgeRust,
              width: 1.8,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeSlate,
                  fontSize: 12.5,
                  height: 1.45,
                ),
                children: [
                  const TextSpan(text: 'I agree to the '),
                  TextSpan(
                    text: 'Terms of Service',
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeAmber,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                    recognizer: TapGestureRecognizer()..onTap = onTapTerms,
                  ),
                  const TextSpan(text: ' and '),
                  TextSpan(
                    text: 'Privacy Policy',
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeAmber,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                    recognizer: TapGestureRecognizer()..onTap = onTapPrivacy,
                  ),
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

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 52,
        decoration: BoxDecoration(
          color: const Color(0xFFFAF0E6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: ForgeColors.forgeBorder.withValues(alpha: 0.85),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/google_logo.png',
              width: 20,
              height: 20,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.g_mobiledata,
                size: 24,
                color: Color(0xFF4285F4),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Google',
              style: GoogleFonts.inter(
                color: ForgeColors.forgeBlack,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _TermsSection { terms, privacy }

class _TermsDialog extends StatefulWidget {
  const _TermsDialog({required this.focus});
  final _TermsSection focus;

  @override
  State<_TermsDialog> createState() => _TermsDialogState();
}

class _TermsDialogState extends State<_TermsDialog> {
  final _scroll = ScrollController();
  final _termsKey = GlobalKey();
  final _privacyKey = GlobalKey();
  bool _reachedBottom = false;
  bool _confirmTicked = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key =
          widget.focus == _TermsSection.privacy ? _privacyKey : _termsKey;
      final ctx = key.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 280),
          alignment: 0.0,
        );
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

  bool get _canAgree => _reachedBottom && _confirmTicked;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final maxWidth = size.width > 560 ? 520.0 : size.width - 32;
    final maxHeight = size.height * 0.85;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            const Divider(height: 1),
            Flexible(child: _buildBody()),
            const Divider(height: 1),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 18, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.shield_outlined,
              color: ForgeColors.forgeAmber,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Terms & Privacy',
                  style: GoogleFonts.playfairDisplay(
                    color: ForgeColors.forgeBlack,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Please read both sections, then acknowledge below.',
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Scrollbar(
      controller: _scroll,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionAnchor(key: _termsKey),
            const _SectionCard(
              icon: Icons.gavel_rounded,
              title: 'Terms of Service',
              tagline: 'How you and ForgeRoom agree to interact.',
              items: _termsClauses,
            ),
            const SizedBox(height: 18),
            const _OrnamentDivider(),
            const SizedBox(height: 18),
            _SectionAnchor(key: _privacyKey),
            const _SectionCard(
              icon: Icons.lock_outline_rounded,
              title: 'Privacy Policy',
              tagline: 'What we collect and how we protect it.',
              items: _privacyClauses,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Icon(
                  Icons.history_toggle_off_rounded,
                  size: 13,
                  color: ForgeColors.forgeSlate.withValues(alpha: 0.7),
                ),
                const SizedBox(width: 6),
                Text(
                  'Last updated · May 2026',
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeSlate.withValues(alpha: 0.75),
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _reachedBottom
                ? Row(
                    key: const ValueKey('confirm'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: _confirmTicked,
                          onChanged: (v) =>
                              setState(() => _confirmTicked = v ?? false),
                          activeColor: ForgeColors.forgeAmber,
                          checkColor: Colors.white,
                          side: BorderSide(
                            color:
                                ForgeColors.forgeBorder.withValues(alpha: 0.8),
                            width: 1.4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'I have read and understood the Terms of Service and Privacy Policy above.',
                            style: GoogleFonts.inter(
                              color: ForgeColors.forgeBlack,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Container(
                    key: const ValueKey('hint'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.swipe_down_alt_outlined,
                          size: 18,
                          color: ForgeColors.forgeAmber,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Scroll to the bottom to enable acknowledgment.',
                            style: GoogleFonts.inter(
                              color: ForgeColors.forgeBlack,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: ForgeColors.forgeSlate,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: ForgeColors.forgeBorder.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  child: Text(
                    'Decline',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed:
                      _canAgree ? () => Navigator.of(context).pop(true) : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ForgeColors.forgeAmber,
                    foregroundColor: ForgeColors.forgeCream,
                    disabledBackgroundColor:
                        ForgeColors.forgeAmber.withValues(alpha: 0.35),
                    disabledForegroundColor:
                        ForgeColors.forgeCream.withValues(alpha: 0.85),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: _canAgree ? 4 : 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'I Agree',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionAnchor extends StatelessWidget {
  const _SectionAnchor({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Clause {
  const _Clause({required this.lead, required this.body});
  final String lead;
  final String body;
}

const List<_Clause> _termsClauses = [
  _Clause(
    lead: 'Lawful Use & Account Security',
    body:
        'You agree to use ForgeRoom only for lawful interior-design purposes and to keep your login credentials confidential. You are responsible for all activity that happens under your account.',
  ),
  _Clause(
    lead: 'AI Suggestions, Not Advice',
    body:
        'AI renders are inspiration, not professional engineering. We do not warrant that suggestions are structurally feasible or compliant with local building codes. Consult a licensed designer or contractor before construction.',
  ),
  _Clause(
    lead: 'Your Content & Licensing',
    body:
        'You confirm that you own the rights to any photo or text you upload, and grant ForgeRoom a non-exclusive license to process that content through third-party AI providers (such as OpenAI and Anthropic) for the service you requested.',
  ),
  _Clause(
    lead: 'Subscriptions & Termination',
    body:
        'Subscriptions, credits, and refunds (if any) follow the terms shown at checkout. We may suspend or terminate accounts that violate these terms, attempt to reverse-engineer the service, or abuse generation quotas.',
  ),
  _Clause(
    lead: 'Liability Limits',
    body:
        'ForgeRoom is provided on an "as is" basis. To the maximum extent permitted by law, our liability for any claim arising from your use is limited to the amount you paid in the prior 12 months.',
  ),
];

const List<_Clause> _privacyClauses = [
  _Clause(
    lead: 'What We Collect',
    body:
        'Account info (name, email, hashed password), uploaded room photos, design prompts, generated outputs, and basic device or usage data needed to keep the service reliable.',
  ),
  _Clause(
    lead: 'How We Use It',
    body:
        'To operate the service, secure your account, and improve quality. We do not sell your personal information. Aggregate, anonymized usage may be used to evaluate model performance.',
  ),
  _Clause(
    lead: 'Sharing with AI Providers',
    body:
        'Your images and prompts are forwarded to AI providers (OpenAI, Anthropic, and similar) solely to fulfill your generation request. They process content under their own terms and do not retain it for training unless you opt in.',
  ),
  _Clause(
    lead: 'Your Controls',
    body:
        'You may export or delete your account and design history at any time from account settings. We retain backups for up to 30 days after deletion for disaster recovery, then permanently erase them.',
  ),
  _Clause(
    lead: 'Contact',
    body:
        'For privacy questions or data requests, email privacy@forgeroom.app. By tapping "I Agree" below, you confirm you have read and understood both sections.',
  ),
];

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.tagline,
    required this.items,
  });

  final IconData icon;
  final String title;
  final String tagline;
  final List<_Clause> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ForgeColors.forgeBorder.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.45),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.10),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: ForgeColors.forgeRust,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.playfairDisplay(
                          color: ForgeColors.forgeBlack,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          height: 1.1,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tagline,
                        style: GoogleFonts.fraunces(
                          color: ForgeColors.forgeSlate,
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            height: 1,
            color: ForgeColors.forgeBorder.withValues(alpha: 0.45),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  _ClauseItem(index: i + 1, clause: items[i]),
                  if (i != items.length - 1) const SizedBox(height: 14),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClauseItem extends StatelessWidget {
  const _ClauseItem({required this.index, required this.clause});
  final int index;
  final _Clause clause;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.55),
              width: 1.2,
            ),
          ),
          child: Text(
            '$index',
            style: GoogleFonts.jetBrainsMono(
              color: ForgeColors.forgeRust,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  clause.lead,
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeBlack,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                clause.body,
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeBlack.withValues(alpha: 0.78),
                  fontSize: 12.5,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrnamentDivider extends StatelessWidget {
  const _OrnamentDivider();
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ForgeColors.forgeBorder.withValues(alpha: 0.0),
                  ForgeColors.forgeBorder.withValues(alpha: 0.7),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Icon(
            Icons.diamond_outlined,
            size: 11,
            color: ForgeColors.forgeAmber.withValues(alpha: 0.85),
          ),
        ),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ForgeColors.forgeBorder.withValues(alpha: 0.7),
                  ForgeColors.forgeBorder.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AmberButtonLoader extends StatefulWidget {
  const _AmberButtonLoader();
  @override
  State<_AmberButtonLoader> createState() => _AmberButtonLoaderState();
}

class _AmberButtonLoaderState extends State<_AmberButtonLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = ((_ctrl.value + i * 0.18) % 1.0);
            final t = (1 - (phase * 2 - 1).abs()).clamp(0.0, 1.0);
            final eased = Curves.easeInOut.transform(t);
            final scale = 0.6 + 0.55 * eased;
            final opacity = 0.45 + 0.55 * eased;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeCream.withValues(alpha: opacity),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.white.withValues(alpha: opacity * 0.5),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
