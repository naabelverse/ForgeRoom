import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

import '../utils/theme.dart';
import 'legal_content.dart';

/// Shared frame for login, sign-up and password reset: chalk ground, the
/// wordmark with its chip strip, a large title, then the form.
class AuthLayout extends StatelessWidget {
  const AuthLayout({super.key, required this.title, this.subtitle, required this.child, this.onBack});
  final String title;
  final String? subtitle;
  final Widget child;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final canPop = onBack != null || Navigator.of(context).canPop();
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.sm, ForgeSpace.gutter, ForgeSpace.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    if (canPop) ...[
                      IconButton(
                        tooltip: 'Back',
                        onPressed: onBack ?? () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back),
                        style: IconButton.styleFrom(padding: EdgeInsets.zero),
                      ),
                      const SizedBox(width: ForgeSpace.xs),
                    ],
                    const Wordmark(),
                  ],
                ),
              ),
              const SizedBox(height: ForgeSpace.xxl),
              Text(title, style: text.displayMedium),
              if (subtitle != null) ...[
                const SizedBox(height: ForgeSpace.sm),
                Text(subtitle!, style: text.bodyLarge?.copyWith(color: ForgeColors.inkSoft)),
              ],
              const SizedBox(height: ForgeSpace.xxl),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// "ForgeRoom" with the five-chip strip under it: the brand mark.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.color = ForgeColors.ink});
  final Color color;

  static const chips = [Color(0xFFA84E2A), Color(0xFFC9A04A), Color(0xFF5D6B3B), Color(0xFFD9C3A5), Color(0xFF2B211A)];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ForgeRoom',
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ForgeRoom', style: ForgeType.display(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4, height: 1, color: color)),
          const SizedBox(height: 5),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in chips) Container(width: 17, height: 4, margin: const EdgeInsets.only(right: 2), color: c),
            ],
          ),
        ],
      ),
    );
  }
}

/// Label above, 16sp field below, optional link beside the label.
class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.obscure = false,
    this.prefixIcon,
    this.suffix,
    this.validator,
    this.inputFormatters,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
    this.labelAction,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final bool obscure;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? labelAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 24,
          child: Row(
            children: [
              // The field below carries this name; read it once, not twice.
              Expanded(child: ExcludeSemantics(child: Text(label, style: Theme.of(context).textTheme.labelMedium))),
              if (labelAction != null) labelAction!,
            ],
          ),
        ),
        const SizedBox(height: ForgeSpace.sm - 2),
        // Run 26, farid 04: the label above isn't tied to the field, so name it.
        FieldButton(button: suffix, field: (slot) => MergeSemantics(child: Semantics(label: label, child: TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          validator: validator,
          inputFormatters: inputFormatters,
          autofillHints: autofillHints,
          textInputAction: textInputAction,
          onFieldSubmitted: onSubmitted,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          style: ForgeType.ui(fontSize: 16, color: ForgeColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
            suffixIcon: slot,
          ),
        )))),
      ],
    );
  }
}

/// AY: a field wrapped in MergeSemantics (to name it) swallows any button
/// inside it, so screen readers never find the eye. [field] gets an empty 48dp
/// [slot] for its suffixIcon and [button] is painted over that slot from
/// outside the merge, as its own node.
class FieldButton extends StatefulWidget {
  const FieldButton({super.key, required this.button, required this.field});
  final Widget? button;
  final Widget Function(Widget? slot) field;

  @override
  State<FieldButton> createState() => _FieldButtonState();
}

class _FieldButtonState extends State<FieldButton> {
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) {
    final button = widget.button;
    if (button == null) return widget.field(null);
    const box = SizedBox(width: 48, height: 48);
    return Stack(
      children: [
        widget.field(CompositedTransformTarget(link: _link, child: box)),
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          child: SizedBox(width: 48, height: 48, child: Center(child: button)),
        ),
      ],
    );
  }
}

/// Eye toggle for password fields; 48dp target, labelled for screen readers.
class PasswordToggle extends StatelessWidget {
  const PasswordToggle({super.key, required this.visible, required this.onTap});
  final bool visible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: visible ? 'Hide password' : 'Show password',
      onPressed: onTap,
      icon: Icon(visible ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20, color: ForgeColors.inkSoft),
    );
  }
}

/// Inline error under a form: tinted, with an icon so colour is not the only
/// signal, announced to screen readers. It scrolls itself into view when it
/// appears or changes: on a long form it would otherwise show below the fold.
class ErrorNote extends StatefulWidget {
  const ErrorNote(this.message, {super.key});
  final String message;

  @override
  State<ErrorNote> createState() => _ErrorNoteState();
}

class _ErrorNoteState extends State<ErrorNote> {
  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(ErrorNote old) {
    super.didUpdateWidget(old);
    if (old.message != widget.message) _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Scrollable.ensureVisible(context,
            alignment: 0.5,
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250));
      });

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: ForgeSpace.md, vertical: ForgeSpace.md - 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFBECEA),
          borderRadius: BorderRadius.circular(ForgeRadius.control),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.error_outline, size: 18, color: ForgeColors.danger),
            ),
            const SizedBox(width: ForgeSpace.sm),
            Expanded(child: Text(message, style: ForgeType.ui(fontSize: 14, height: 1.4, color: const Color(0xFF8A1C12)))),
          ],
        ),
      ),
    );
  }
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ForgeSpace.md),
          child: Text('or', style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}

class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset(
            'assets/images/google_logo.png',
            width: 18,
            height: 18,
            errorBuilder: (_, __, ___) => const Icon(Icons.g_mobiledata, size: 22),
          ),
          const SizedBox(width: ForgeSpace.md - 2),
          const Flexible(child: Text('Continue with Google', textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// Shown under "Continue with Google": Google sign-in can create an account
/// without the sign-up checkbox, so this is where those users accept the terms.
class GoogleTermsNote extends StatelessWidget {
  const GoogleTermsNote({super.key});

  @override
  Widget build(BuildContext context) {
    final style = ForgeType.ui(fontSize: 12.5, height: 1.45, color: ForgeColors.inkSoft);
    final link = style.copyWith(fontWeight: FontWeight.w600, color: ForgeColors.green, decoration: TextDecoration.underline, decorationColor: ForgeColors.green);
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          const TextSpan(text: 'By continuing with Google, you agree to the '),
          TextSpan(text: 'Terms of Service', style: link, recognizer: TapGestureRecognizer()..onTap = () => showLegalViewer(context)),
          const TextSpan(text: ' and '),
          TextSpan(text: 'Privacy Policy', style: link, recognizer: TapGestureRecognizer()..onTap = () => showLegalViewer(context, focus: LegalSection.privacy)),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

/// "Don't have an account? Sign up" row; the action is a real 44dp button.
class AuthSwitchLink extends StatelessWidget {
  const AuthSwitchLink({super.key, required this.prompt, required this.action, required this.onTap});
  final String prompt;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(child: Text(prompt, style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.inkSoft))),
        TextButton(onPressed: onTap, child: Text(action)),
      ],
    );
  }
}
