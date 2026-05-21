import 'package:flutter/material.dart';
import '../utils/theme.dart';

class ForgeBottomNav extends StatelessWidget {
  const ForgeBottomNav({super.key, required this.currentIndex, required this.onTap});
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: ForgeColors.forgeBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _NavItem(icon: Icons.home_outlined, label: 'Home', index: 0,
                current: currentIndex, onTap: onTap),
            _NavItem(icon: Icons.add_circle_outline, label: 'Design', index: 1,
                current: currentIndex, onTap: onTap),
            _NavItem(icon: Icons.history, label: 'History', index: 2,
                current: currentIndex, onTap: onTap),
            _NavItem(icon: Icons.person_outline, label: 'Profile', index: 3,
                current: currentIndex, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.index,
    required this.current,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int index;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final selected = index == current;
    final color = selected ? ForgeColors.forgeAmber : ForgeColors.forgeSlate;
    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 11, color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
            ],
          ),
        ),
      ),
    );
  }
}