import 'package:flutter/material.dart';
import '../utils/theme.dart';
import 'forge_card.dart';

class DesignSection extends StatelessWidget {
  const DesignSection({
    super.key,
    required this.title,
    required this.items,
    this.icon,
  });

  final String title;
  final List<String> items;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return ForgeCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: ForgeColors.forgeAmber),
              const SizedBox(width: 8),
            ],
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ]),
          const SizedBox(height: 12),
          ...items.asMap().entries.map((entry) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 6, right: 10),
                      width: 6, height: 6,
                      decoration: const BoxDecoration(
                        color: ForgeColors.forgeAmber,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(child: Text(entry.value,
                        style: Theme.of(context).textTheme.bodyMedium)),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}