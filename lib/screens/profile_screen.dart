import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/editorial_header.dart';
import 'login_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.scrollController});

  /// Scrolls the profile feed; owned by HomeScreen so re-tapping the active
  /// Profile tab returns to the top.
  final ScrollController? scrollController;

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Text(
          'Sign out?',
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'You will need to sign in again to view your saved designs.',
          style: GoogleFonts.fraunces(
            color: ForgeColors.forgeSlate,
            fontStyle: FontStyle.italic,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: ForgeColors.forgeBlack),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Sign out',
              style: GoogleFonts.inter(
                color: ForgeColors.forgeError,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (!context.mounted) return;
    await context.read<AuthNotifier>().logout();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      ForgeAnimations.fadeThrough(const LoginScreen()),
      (_) => false,
    );
  }

  String _initials(String? full) {
    if (full == null || full.trim().isEmpty) return 'U';
    final parts = full.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final user = auth.service.currentUser;
    final history = context.watch<DesignFlowProvider>().history;

    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      body: SafeArea(
        child: ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            ForgeAnimations.fadeInUp(const EditorialPageHeader(
              eyebrow: 'Your account',
              title: 'Profile',
            )),
            const SizedBox(height: 20),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 80),
              _ProfileCard(
                name: user?.name ?? 'Guest',
                email: user?.email ?? '',
                initials: _initials(user?.name),
                onEdit: () => _comingSoon(context, 'Edit profile'),
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 140),
              _StatsRow(history: history),
            ),
            const SizedBox(height: 18),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 200),
              _MenuSection(
                title: 'Preferences',
                items: [
                  _MenuItem(
                    icon: Icons.notifications_none_rounded,
                    label: 'Notifications',
                    trailing: 'Coming soon',
                    onTap: () => _comingSoon(context, 'Notifications'),
                  ),
                  _MenuItem(
                    icon: Icons.palette_outlined,
                    label: 'Default style',
                    trailing: 'Auto',
                    onTap: () => _comingSoon(context, 'Default style'),
                  ),
                  _MenuItem(
                    icon: Icons.straighten_rounded,
                    label: 'Measurement unit',
                    trailing: 'cm',
                    onTap: () => _comingSoon(context, 'Measurement unit'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 260),
              _MenuSection(
                title: 'Account & Security',
                items: [
                  _MenuItem(
                    icon: Icons.lock_outline_rounded,
                    label: 'Change password',
                    onTap: () => _comingSoon(context, 'Change password'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 320),
              _MenuSection(
                title: 'About',
                items: [
                  _MenuItem(
                    icon: Icons.info_outline_rounded,
                    label: 'About ForgeRoom',
                    onTap: () => _aboutDialog(context),
                  ),
                  _MenuItem(
                    icon: Icons.shield_outlined,
                    label: 'Privacy policy',
                    onTap: () => _comingSoon(context, 'Privacy policy'),
                  ),
                  _MenuItem(
                    icon: Icons.description_outlined,
                    label: 'Terms of service',
                    onTap: () => _comingSoon(context, 'Terms of service'),
                  ),
                  _MenuItem(
                    icon: Icons.help_outline_rounded,
                    label: 'Help & support',
                    onTap: () => _comingSoon(context, 'Help & support'),
                  ),
                  _MenuItem(
                    icon: Icons.star_outline_rounded,
                    label: 'Rate ForgeRoom',
                    onTap: () => _comingSoon(context, 'Rate ForgeRoom'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 380),
              _MenuSection(
                items: [
                  _MenuItem(
                    icon: Icons.logout_rounded,
                    label: 'Sign out',
                    color: ForgeColors.forgeError,
                    onTap: () => _logout(context),
                    showChevron: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                'ForgeRoom · v1.0.0',
                style: GoogleFonts.fraunces(
                  color: ForgeColors.forgeSlate.withValues(alpha: 0.7),
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ],
        ),
      ),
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

  void _comingSoon(BuildContext context, String label) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ForgeColors.forgeBlack,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Text(
          '$label — coming soon',
          style: GoogleFonts.inter(
            color: ForgeColors.forgeCream,
            fontSize: 13,
          ),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.email,
    required this.initials,
    required this.onEdit,
  });
  final String name;
  final String email;
  final String initials;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ForgeColors.forgeBorder),
        boxShadow: [
          BoxShadow(
            color: ForgeColors.forgeAmber.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar — matches home page _AvatarChip styling (amber tint + rust
          // initials in Fraunces) so the two screens read as one product.
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ForgeColors.forgeAmber.withValues(alpha: 0.16),
              border: Border.all(color: ForgeColors.forgeBorder),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: GoogleFonts.fraunces(
                color: ForgeColors.forgeRust,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    color: ForgeColors.forgeBlack,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  email.isEmpty ? 'No email' : email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.verified_outlined,
                        size: 10,
                        color: ForgeColors.forgeRust,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Member',
                        style: GoogleFonts.inter(
                          color: ForgeColors.forgeRust,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          _EditButton(onTap: onEdit),
        ],
      ),
    );
  }
}

class _EditButton extends StatelessWidget {
  const _EditButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Edit profile',
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ForgeColors.forgeAmber.withValues(alpha: 0.16),
              border: Border.all(color: ForgeColors.forgeBorder),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.edit_outlined,
              color: ForgeColors.forgeRust,
              size: 16,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.history});
  final List history;

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context) {
    final total = history.length;
    final styles = history.map((d) => d.style).where((s) => s != null && s.toString().isNotEmpty).toSet().length;
    final rooms = history.map((d) => d.roomType).where((r) => r != null && r.toString().isNotEmpty).toSet().length;

    final now = DateTime.now();
    final memberSince = 'Member since ${_months[now.month - 1]} ${now.year}';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            child: Row(
              children: [
                Expanded(child: _StatBlock(value: '$total', label: 'Designs')),
                Expanded(child: _StatBlock(value: '$rooms', label: 'Rooms')),
                Expanded(child: _StatBlock(value: '$styles', label: 'Styles')),
              ],
            ),
          ),
          const Divider(height: 1, color: ForgeColors.forgeBorder),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_today_rounded,
                  size: 12,
                  color: ForgeColors.forgeRust,
                ),
                const SizedBox(width: 6),
                Text(
                  memberSince,
                  style: GoogleFonts.fraunces(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 11,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

class _MenuSection extends StatelessWidget {
  const _MenuSection({this.title, required this.items});
  final String? title;
  final List<_MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title!.toUpperCase(),
              style: GoogleFonts.inter(
                color: ForgeColors.forgeSlate,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
          ),
        ],
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Column(
            children: List.generate(items.length, (i) {
              final item = items[i];
              final last = i == items.length - 1;
              return Container(
                decoration: BoxDecoration(
                  border: last
                      ? null
                      : const Border(
                          bottom: BorderSide(color: ForgeColors.forgeBorder),
                        ),
                ),
                child: item,
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.trailing,
    this.showChevron = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final String? trailing;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final c = color ?? ForgeColors.forgeBlack;
    final isDestructive = color == ForgeColors.forgeError;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isDestructive
                      ? ForgeColors.forgeError.withValues(alpha: 0.08)
                      : ForgeColors.forgeAmber.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isDestructive ? ForgeColors.forgeError : ForgeColors.forgeRust,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.inter(
                    color: c,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (trailing != null) ...[
                Text(
                  trailing!,
                  style: GoogleFonts.fraunces(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (showChevron)
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: c.withValues(alpha: 0.35),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
