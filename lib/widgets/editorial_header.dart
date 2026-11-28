import 'package:flutter/material.dart';

import '../utils/theme.dart';

/// Page title for the tab screens (Explore, Design, History, Profile).
/// [eyebrow] is shown as a one-line note *under* the title: nothing sits
/// above a heading.
class EditorialPageHeader extends StatelessWidget {
  const EditorialPageHeader({super.key, this.eyebrow, required this.title, this.trailing});

  final String? eyebrow;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: text.headlineLarge),
              if (eyebrow != null) ...[
                const SizedBox(height: ForgeSpace.xs),
                Text(eyebrow!, style: text.bodyMedium?.copyWith(color: ForgeColors.inkSoft)),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Section title inside a page, with an optional text action on the right.
class EditorialSectionTitle extends StatelessWidget {
  const EditorialSectionTitle({super.key, required this.title, this.subtitle, this.action, this.onAction});

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: text.headlineSmall),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: text.bodyMedium?.copyWith(color: ForgeColors.inkSoft)),
              ],
            ],
          ),
        ),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}
