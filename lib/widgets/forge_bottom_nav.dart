import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/forge_animations.dart';
import '../utils/theme.dart';

/// Bottom nav with five labelled items: Home, Explore, Design, History,
/// Profile. Tab indices: 0 = Home, 1 = Explore, 2 = Design, 3 = History,
/// 4 = Profile. A floating espresso pill; Design is the clay circle.
class ForgeBottomNav extends StatelessWidget {
  const ForgeBottomNav({super.key, required this.currentIndex, required this.onTap});
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(color: ForgeColors.ink, borderRadius: BorderRadius.circular(34)),
          child: Row(
            children: [
              _NavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home', index: 0, current: currentIndex, onTap: onTap),
              _NavItem(icon: Icons.search_outlined, activeIcon: Icons.search_rounded, label: 'Explore', index: 1, current: currentIndex, onTap: onTap),
              _DesignItem(active: currentIndex == 2, onTap: () => onTap(2)),
              _NavItem(icon: Icons.bookmark_border, activeIcon: Icons.bookmark_rounded, label: 'History', index: 3, current: currentIndex, onTap: onTap),
              _NavItem(icon: Icons.person_outline, activeIcon: Icons.person_rounded, label: 'Profile', index: 4, current: currentIndex, onTap: onTap),
            ],
          ),
        ),
      ),
    );
  }
}

/// The nav pill while the design form is open: a close button, then the form's
/// main action. Takes the nav's place so the form keeps one bottom bar.
class ForgeActionNav extends StatelessWidget {
  const ForgeActionNav({super.key, this.onClose, required this.child});
  final VoidCallback? onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: ForgeColors.ink, borderRadius: BorderRadius.circular(34)),
          child: Row(
            children: [
              if (onClose != null) ...[
                Semantics(
                  button: true,
                  label: 'Close design',
                  excludeSemantics: true,
                  child: Pressable(
                    scale: 0.94,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onClose!();
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(color: ForgeColors.forgeCharcoal, shape: BoxShape.circle),
                      child: const Icon(Icons.close_rounded, color: ForgeColors.forgeCream, size: 26),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.index,
    required this.current,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int index;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final selected = index == current;
    final color = selected ? const Color(0xFFF3C8A8) : const Color(0xFFC9BBA9);
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          scale: 0.94,
          onTap: () {
            HapticFeedback.selectionClick();
            onTap(index);
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? activeIcon : icon, color: color, size: 24),
              const SizedBox(height: 3),
              Text(
                label,
                style: ForgeType.ui(fontSize: 12, color: color, fontWeight: selected ? FontWeight.w700 : FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesignItem extends StatelessWidget {
  const _DesignItem({required this.active, required this.onTap});
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: active ? 'Close design' : 'Start new design',
        excludeSemantics: true,
        child: Pressable(
          scale: 0.94,
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Center(
            child: Container(
              width: 50,
              height: 50,
              decoration: const BoxDecoration(color: ForgeColors.clay, shape: BoxShape.circle),
              child: AnimatedSwitcher(
                duration: ForgeMotion.fast,
                transitionBuilder: (child, anim) => RotationTransition(
                  turns: Tween<double>(begin: 0.75, end: 1).animate(anim),
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: Icon(active ? Icons.close_rounded : Icons.add_rounded, key: ValueKey(active), color: ForgeColors.forgeCream, size: 26),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
