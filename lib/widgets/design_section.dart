import 'package:flutter/material.dart';

import '../utils/theme.dart';

/// A report list (layout steps, decoration ideas) on one paper card, items
/// parted by hairlines. The visible title lives outside, with the section.
class DesignSection extends StatelessWidget {
  const DesignSection({super.key, required this.title, required this.items, this.icon});

  final String title;
  final List<String> items;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: title,
      child: Container(
        decoration: BoxDecoration(
          color: ForgeColors.paper,
          borderRadius: BorderRadius.circular(ForgeRadius.card),
          border: Border.all(color: ForgeColors.line),
        ),
        child: Column(
          children: [
            for (final (i, item) in items.indexed) ...[
              if (i > 0) const Divider(indent: ForgeSpace.lg, endIndent: ForgeSpace.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: ForgeSpace.lg, vertical: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 8, right: ForgeSpace.md),
                      width: 6,
                      height: 6,
                      color: ForgeColors.green,
                    ),
                    Expanded(child: Text(item, style: ForgeType.ui(fontSize: 15, height: 1.5, color: ForgeColors.ink))),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
