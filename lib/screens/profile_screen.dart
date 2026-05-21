import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_button.dart';
import '../widgets/forge_card.dart';
import '../widgets/section_header.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await context.read<AuthNotifier>().logout();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      ForgeAnimations.fadeThrough(const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final user = auth.service.currentUser;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ForgeAnimations.fadeInUp(const SectionHeader(title: 'Profile')),
        ForgeAnimations.fadeInUp(
          delay: const Duration(milliseconds: 80),
          ForgeCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: ForgeColors.forgeBlack,
                  child: Text(
                    (user?.name.isNotEmpty == true ? user!.name[0] : 'U').toUpperCase(),
                    style: const TextStyle(
                      color: ForgeColors.forgeCream,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user?.name ?? 'Guest',
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(user?.email ?? '',
                          style: const TextStyle(color: ForgeColors.forgeSlate)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        ForgeAnimations.fadeInUp(
          delay: const Duration(milliseconds: 160),
          ForgeCard(
            child: Column(
              children: [
                _Row(icon: Icons.info_outline, label: 'About ForgeRoom',
                    onTap: () => _aboutDialog(context)),
                const Divider(height: 1, color: ForgeColors.forgeBorder),
                _Row(icon: Icons.logout, label: 'Sign out',
                    color: ForgeColors.forgeError,
                    onTap: () => _logout(context)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _aboutDialog(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'ForgeRoom',
      applicationVersion: '1.0.0',
      applicationLegalese:
          'Multi-modal AI-assisted interior design for Malaysian first-time homeowners and students.',
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? ForgeColors.forgeBlack;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, color: c, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(color: c, fontWeight: FontWeight.w500))),
            Icon(Icons.arrow_forward_ios, size: 14, color: c.withValues(alpha: 0.4)),
          ],
        ),
      ),
    );
  }
}