import 'package:flutter/material.dart';
import '../utils/theme.dart';

class StyleCard extends StatelessWidget {
  const StyleCard({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? ForgeColors.forgeBlack : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? ForgeColors.forgeBlack : ForgeColors.forgeBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? ForgeColors.forgeCream : ForgeColors.forgeBlack,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}