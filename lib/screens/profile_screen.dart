import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/auth_notifier.dart';
import '../providers/design_flow_provider.dart';
import '../providers/notifications_provider.dart';
import '../services/auth_service.dart';
import '../models/billing.dart';
import '../utils/default_style.dart';
import '../utils/forge_animations.dart';
import '../utils/measurement_unit.dart';
import '../utils/notification_prefs.dart';
import '../utils/theme.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart' show FieldButton;
import '../widgets/editorial_header.dart';
import '../widgets/default_style_sheet.dart';
import '../widgets/legal_content.dart';
import '../widgets/measurement_unit_sheet.dart';
import '../widgets/paywall_sheet.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/support_sheets.dart';
import 'landing_screen.dart';
import 'license_screen.dart';
import '../widgets/forge_mark.dart';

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
          borderRadius: BorderRadius.circular(ForgeRadius.card),
        ),
        title: Text(
          'Sign out?',
          style: ForgeType.display(
            color: ForgeColors.forgeBlack,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'You will need to sign in again to view your saved designs.',
          style: ForgeType.display(
            color: ForgeColors.forgeSlate,

          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: ForgeType.ui(color: ForgeColors.forgeBlack),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Sign out',
              style: ForgeType.ui(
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
    // Don't show this account's designs to whoever signs in next.
    context.read<DesignFlowProvider>()
      ..history = const []
      ..clearBilling();
    // Same screen as a signed-out app start (splash_screen.dart).
    Navigator.pushAndRemoveUntil(
      context,
      ForgeAnimations.fadeThrough(const LandingScreen()),
      (_) => false,
    );
  }

  Future<void> _deleteAccount(BuildContext context, bool hasPassword) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (ctx) => _DeleteAccountDialog(hasPassword: hasPassword),
    );
    if (deleted != true || !context.mounted) return;
    context.read<DesignFlowProvider>()
      ..history = const []
      ..clearBilling();
    Navigator.pushAndRemoveUntil(
      context,
      ForgeAnimations.fadeThrough(const LandingScreen()),
      (_) => false,
    );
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
              title: 'Profile',
            )),
            const SizedBox(height: 12),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 80),
              _ProfileCard(
                name: user?.name ?? 'Guest',
                avatarUrl: user?.avatarUrl,
                onEdit: () => _editProfile(
                  context,
                  user?.name ?? '',
                  user?.avatarUrl,
                  user?.isGoogleUser ?? false,
                ),
              ),
            ),
            const SizedBox(height: 14),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 140),
              _StatsRow(history: history, memberSince: user?.createdAt),
            ),
            const SizedBox(height: 18),
            const _PlanSection(),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 200),
              _MenuSection(
                title: 'Preferences',
                items: [
                  _MenuItem(
                    icon: Icons.notifications_none_rounded,
                    label: 'Notifications',
                    onTap: () => _notificationPreferences(context),
                  ),
                  const _DefaultStyleRow(),
                  const _MeasurementUnitRow(),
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
                    onTap: () => _changePassword(
                      context,
                      user?.hasPassword ?? true,
                    ),
                  ),
                  _MenuItem(
                    icon: Icons.delete_outline_rounded,
                    label: 'Delete account',
                    color: ForgeColors.forgeError,
                    onTap: () => _deleteAccount(
                      context,
                      user?.hasPassword ?? true,
                    ),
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
                    onTap: () =>
                        showLegalViewer(context, focus: LegalSection.privacy),
                  ),
                  _MenuItem(
                    icon: Icons.description_outlined,
                    label: 'Terms of service',
                    onTap: () =>
                        showLegalViewer(context, focus: LegalSection.terms),
                  ),
                  _MenuItem(
                    icon: Icons.help_outline_rounded,
                    label: 'Help & support',
                    onTap: () => showHelpSupportSheet(context),
                  ),
                  _MenuItem(
                    icon: Icons.star_outline_rounded,
                    label: 'Rate ForgeRoom',
                    onTap: () => showRateAppSheet(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Run 27 (mockup C + b): the header shows the name only; the
            // e-mail sits here, breaking only after '@' on narrow screens.
            if ((user?.email ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  'Signed in as ${user!.email.replaceFirst('@', '@​')}',
                  style: ForgeType.ui(
                      fontSize: 13, color: ForgeColors.inkSoft),
                ),
              ),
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
            const SizedBox(height: 30),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 440),
              const _AppBranding(),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _aboutDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: ForgeColors.forgeBlack.withValues(alpha: 0.48),
      builder: (ctx) => _AboutForgeRoomDialog(
        // Hands off to Flutter's standard licenses page after closing the
        // custom modal, so the two views don't stack on top of each other.
        onViewLicenses: () {
          Navigator.of(ctx).pop();
          showForgeLicensePage(context);
        },
      ),
    );
  }

  Future<void> _editProfile(
    BuildContext context,
    String currentName,
    String? currentAvatarUrl,
    bool isGoogleUser,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
      ),
      builder: (ctx) => _EditProfileSheet(
        initialName: currentName,
        initialAvatarUrl: currentAvatarUrl,
        isGoogleUser: isGoogleUser,
      ),
    );
  }

  Future<void> _changePassword(BuildContext context, bool hasPassword) async {
    // Google-only accounts have no password to change.
    if (!hasPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ForgeColors.forgeBlack,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            "Your account uses Google sign-in — there's no password to change.",
            style: ForgeType.ui(
              color: ForgeColors.forgeCream,
              fontSize: 13,
            ),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
      ),
      builder: (ctx) => const _ChangePasswordSheet(),
    );
  }

  Future<void> _notificationPreferences(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
      ),
      builder: (ctx) => const _NotificationPreferencesSheet(),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.onEdit,
    this.avatarUrl,
  });
  final String name;
  final VoidCallback onEdit;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Responsive guard: on narrow cards (small screens or large system
          // font scales) collapse the Edit button to an icon-only pill so the
          // email column keeps the room it needs to stay fully visible.
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final compactEdit = constraints.maxWidth < 290 * scale;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Avatar — Google photo / custom upload when present, otherwise
              // the shared initials avatar. Same widget the home screen uses,
              // so the two screens read as one product.
              ProfileAvatar(
                size: 62,
                name: name,
                avatarUrl: avatarUrl,
                border: Border.all(color: ForgeColors.forgeBorder),
              ),
              const SizedBox(width: 16),
              // Name + full email. Takes all the space the avatar and (compact)
              // Edit button don't, so the email is never squeezed off-screen.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ForgeType.display(
                        color: ForgeColors.forgeBlack,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _EditButton(onTap: onEdit, compact: compactEdit),
            ],
          );
        },
      ),
    );
  }
}

class _EditButton extends StatelessWidget {
  const _EditButton({required this.onTap, this.compact = false});
  final VoidCallback onTap;

  /// When true, render an icon-only pill (no "Edit" label) to reclaim
  /// horizontal space for the email on narrow cards.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Edit profile',
      button: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(ForgeRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(ForgeRadius.control),
          onTap: onTap,
          child: Container(
            padding: compact
                ? const EdgeInsets.all(10)
                : const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ForgeRadius.control),
              color: ForgeColors.paper,
              border: Border.all(color: ForgeColors.line),
            ),
            child: compact
                ? const Icon(
                    Icons.edit_outlined,
                    color: ForgeColors.ink,
                    size: 16,
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.edit_outlined,
                        color: ForgeColors.ink,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Edit',
                        style: ForgeType.ui(
                          color: ForgeColors.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Premium product-identity footer at the bottom of the profile feed: a
/// mark + serif wordmark, a refined tagline, then a quiet version line.
/// Replaces the old developer-style "ForgeRoom · v1.0.0" label.
class _AppBranding extends StatelessWidget {
  const _AppBranding();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Wordmark — mark + name, the visual anchor of the block.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const ForgeMark(size: 24),
            const SizedBox(width: 8),
            Text(
              'ForgeRoom',
              style: ForgeType.display(
                color: ForgeColors.forgeBlack,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        // Tagline — refined editorial italic, slightly softened.
        Text(
          'AI-assisted interior design',
          textAlign: TextAlign.center,
          style: ForgeType.display(
            color: ForgeColors.forgeSlate.withValues(alpha: 0.85),
            fontSize: 12.5,

            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 10),
        // Version — quiet, low-opacity, clearly secondary.
        Text(
          'Version 1.0.0',
          textAlign: TextAlign.center,
          style: ForgeType.ui(
            color: ForgeColors.inkSoft,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        // Credit — "Naabel" opens the author's LinkedIn.
        TextButton(
          onPressed: () => launchUrl(
            Uri.parse('https://www.linkedin.com/in/naabel1910'),
            mode: LaunchMode.externalApplication,
          ),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 40),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Text.rich(
            TextSpan(
              text: 'Built by ',
              style: ForgeType.ui(
                color: ForgeColors.inkSoft,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              children: [
                TextSpan(
                  text: 'Naabel',
                  style: ForgeType.ui(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ).copyWith(decoration: TextDecoration.underline),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.history, this.memberSince});
  final List history;
  final DateTime? memberSince;

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  Widget build(BuildContext context) {
    final total = history.length;
    final styles = history
        .map((d) => d.style)
        .where((s) => s != null && s.toString().isNotEmpty)
        .toSet()
        .length;
    // Case-insensitive: a typed room ("garage" / "Garage") is one room.
    final rooms = history
        .map((d) => d.roomType?.toString().trim().toLowerCase())
        .where((r) => r != null && r.isNotEmpty)
        .toSet()
        .length;

    final since = memberSince?.toLocal();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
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
          if (since != null) ...[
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
                  'Member since ${_months[since.month - 1]} ${since.year}',
                  style: ForgeType.display(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
            ),
          ],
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
          style: ForgeType.display(
            color: ForgeColors.forgeBlack,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: ForgeType.ui(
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
  const _MenuSection({this.title, this.header, required this.items});
  final String? title;
  final Widget? header; // shown between the title and the card
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title!,
              style: ForgeType.ui(
                color: ForgeColors.ink,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.1,
              ),
            ),
          ),
        ],
        if (header != null) header!,
        if (items.isNotEmpty)
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(ForgeRadius.card),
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
                  color: isDestructive
                      ? ForgeColors.forgeError
                      : ForgeColors.forgeRust,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: ForgeType.ui(
                    color: c,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (trailing != null) ...[
                Text(
                  trailing!,
                  style: ForgeType.display(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12,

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

/// The Preferences → Default style row. Stateful so its trailing label reflects
/// the saved choice on entry and updates live when the user picks a new default
/// in the sheet. Keeps [ProfileScreen] itself stateless, mirroring
/// [_MeasurementUnitRow].
class _DefaultStyleRow extends StatefulWidget {
  const _DefaultStyleRow();

  @override
  State<_DefaultStyleRow> createState() => _DefaultStyleRowState();
}

class _DefaultStyleRowState extends State<_DefaultStyleRow> {
  String _style = DefaultStylePreference.defaultValue;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final value = await DefaultStylePreference.load();
    if (!mounted) return;
    setState(() => _style = value);
  }

  @override
  Widget build(BuildContext context) {
    return _MenuItem(
      icon: Icons.palette_outlined,
      label: 'Default style',
      trailing: _style,
      onTap: () => showDefaultStyleSheet(
        context,
        onChanged: (v) {
          if (!mounted) return;
          setState(() => _style = v);
        },
      ),
    );
  }
}

/// The Preferences → Measurement unit row. Stateful so its trailing code
/// (cm/m/ft/in) reflects the saved unit on entry and updates live when the
/// user picks a new one in the sheet. Keeps [ProfileScreen] itself stateless.
class _MeasurementUnitRow extends StatefulWidget {
  const _MeasurementUnitRow();

  @override
  State<_MeasurementUnitRow> createState() => _MeasurementUnitRowState();
}

class _MeasurementUnitRowState extends State<_MeasurementUnitRow> {
  MeasurementUnit _unit = MeasurementUnitPreference.defaultUnit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final unit = await MeasurementUnitPreference.load();
    if (!mounted) return;
    setState(() => _unit = unit);
  }

  @override
  Widget build(BuildContext context) {
    return _MenuItem(
      icon: Icons.straighten_rounded,
      label: 'Measurement unit',
      trailing: _unit.code,
      onTap: () => showMeasurementUnitSheet(
        context,
        onChanged: (u) {
          if (!mounted) return;
          setState(() => _unit = u);
        },
      ),
    );
  }
}

/// Bottom sheet for editing the signed-in user's display name. Saves through
/// [AuthNotifier.updateProfile], which syncs to the server and refreshes the
/// cached session so the home greeting and profile card update immediately.
class _EditProfileSheet extends StatefulWidget {
  const _EditProfileSheet({
    required this.initialName,
    this.initialAvatarUrl,
    this.isGoogleUser = false,
  });
  final String initialName;
  final String? initialAvatarUrl;

  /// Google accounts sync their photo from Google, so the "Change photo" action
  /// informs the user rather than opening the device gallery.
  final bool isGoogleUser;

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.initialName);
  final _picker = ImagePicker();
  bool _saving = false;

  // Inline validation error for the name field, mirroring registration. Null
  // means the current value is valid.
  String? _nameError;

  // Newly chosen photo, held until the user saves. Null means "keep current".
  Uint8List? _pickedBytes;
  String _pickedContentType = 'image/jpeg';

  @override
  void initState() {
    super.initState();
    // Re-validate, refresh the Save button's enabled state, and update the
    // initials preview as the user edits their name.
    _name.addListener(_onNameChanged);
  }

  void _onNameChanged() {
    setState(() => _nameError = _validateName(_name.text));
  }

  /// Name validation depends on the sign-in method. Google accounts are exempt
  /// from the strict registration rule — their only requirement is a non-empty
  /// name (single-word names like "Madonna" are allowed). Email/password
  /// accounts reuse the exact registration rule.
  String? _validateName(String? v) {
    if (widget.isGoogleUser) {
      final value = v?.trim() ?? '';
      if (value.isEmpty) return 'Enter your name';
      if (value.length > maxNameLength) {
        return 'Name must be $maxNameLength characters or fewer';
      }
      return null;
    }
    return validateFullName(v);
  }

  /// Whether Save should be enabled: the name must be valid, and something must
  /// have actually changed (a new name, or a freshly picked photo).
  bool get _canSave {
    if (_saving) return false;
    if (_validateName(_name.text) != null) return false;
    final nameChanged = _name.text.trim() != widget.initialName.trim();
    return nameChanged || _pickedBytes != null;
  }

  @override
  void dispose() {
    _name.removeListener(_onNameChanged);
    _name.dispose();
    super.dispose();
  }

  /// Entry point for the "Change photo" action. Google accounts have their
  /// photo synced from Google, so we explain that instead of opening the
  /// gallery; email/password accounts get the normal picker.
  void _onChangePhoto() {
    if (_saving) return;
    if (widget.isGoogleUser) {
      ScaffoldMessenger.of(context).showSnackBar(
        _snack('Photo is synced from your Google account'),
      );
      return;
    }
    _choosePhotoSource();
  }

  /// Lets the user choose where the new photo comes from — the device camera
  /// or the photo library — then hands off to [_pickFrom].
  Future<void> _choosePhotoSource() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: ForgeColors.forgeBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            _PhotoSourceTile(
              icon: Icons.photo_camera_outlined,
              label: 'Take a photo',
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            _PhotoSourceTile(
              icon: Icons.photo_library_outlined,
              label: 'Choose from gallery',
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;
    await _pickFrom(source);
  }

  Future<void> _pickFrom(ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final x = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        imageQuality: 85,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedBytes = bytes;
        _pickedContentType =
            x.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
      });
    } catch (_) {
      messenger.showSnackBar(
        _snack('Could not open photo', isError: true),
      );
    }
  }

  Future<void> _save() async {
    // Guard against a stale tap; the button is normally disabled when invalid.
    if (!_canSave) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final name = _name.text.trim();
    setState(() => _saving = true);
    try {
      await context.read<AuthNotifier>().updateProfile(
            name: name,
            avatarBytes: _pickedBytes,
            avatarContentType: _pickedContentType,
          );
      navigator.pop();
      messenger.showSnackBar(_snack('Profile updated'));
    } on AuthException catch (e) {
      // The server's own reason (e.g. a name over its length limit).
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(_snack(e.message, isError: true));
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        _snack('Something went wrong. Please try again.', isError: true),
      );
    }
  }

  SnackBar _snack(String message, {bool isError = false}) {
    return SnackBar(
      backgroundColor:
          isError ? ForgeColors.forgeError : ForgeColors.forgeBlack,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Text(
        message,
        style: ForgeType.ui(color: ForgeColors.forgeCream, fontSize: 13),
      ),
      duration: const Duration(seconds: 2),
    );
  }

  Widget _avatarPreview() {
    if (_pickedBytes != null) {
      return Image.memory(_pickedBytes!,
          width: 92, height: 92, fit: BoxFit.cover);
    }
    final url = widget.initialAvatarUrl;
    if (url != null && url.isNotEmpty) {
      return Image.network(
        url,
        width: 92,
        height: 92,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _avatarFallback(),
      );
    }
    return _avatarFallback();
  }

  Widget _avatarFallback() {
    // Email/password users with no photo: show the generated initials avatar,
    // reflecting the name currently in the field so it updates as they type.
    return Container(
      width: 92,
      height: 92,
      color: ProfileAvatar.initialsBackground,
      alignment: Alignment.center,
      child: Text(
        initialsFromName(_name.text),
        style: ForgeType.display(
          color: ProfileAvatar.initialsForeground,
          fontSize: 36,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: ForgeColors.forgeBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.edit_outlined,
                    color: ForgeColors.forgeRust,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Edit profile',
                    style: ForgeType.display(
                      color: ForgeColors.forgeBlack,
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Center(
              child: GestureDetector(
                onTap: _saving ? null : _onChangePhoto,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.16),
                    border: Border.all(
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.30),
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  clipBehavior: Clip.antiAlias,
                  child: _avatarPreview(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(ForgeRadius.control),
                child: InkWell(
                  borderRadius: BorderRadius.circular(ForgeRadius.control),
                  onTap: _saving ? null : _onChangePhoto,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(ForgeRadius.control),
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.10),
                      border: Border.all(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.photo_camera_outlined,
                          color: ForgeColors.forgeRust,
                          size: 15,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Change photo',
                          style: ForgeType.ui(
                            color: ForgeColors.forgeRust,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Name',
              style: ForgeType.ui(
                color: ForgeColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              autofocus: true,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
              style: ForgeType.ui(
                fontSize: 15,
                color: ForgeColors.forgeBlack,
              ),
              decoration: InputDecoration(
                hintText: 'Your name',
                hintStyle: ForgeType.ui(
                  color: ForgeColors.forgeSlate,
                  fontSize: 15,
                ),
                errorText: _nameError,
                errorStyle: ForgeType.ui(
                  color: ForgeColors.forgeError,
                  fontSize: 12,
                ),
                prefixIcon: const Icon(
                  Icons.person_outline_rounded,
                  color: ForgeColors.forgeSlate,
                  size: 19,
                ),
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                filled: true,
                fillColor: ForgeColors.forgeSurface,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: ForgeColors.forgeBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: ForgeColors.forgeBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: ForgeColors.forgeAmber, width: 1.5),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: ForgeColors.forgeError, width: 1.2),
                ),
                focusedErrorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: ForgeColors.forgeError, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                // Cancel — quiet secondary action that recedes.
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(ForgeRadius.control),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(ForgeRadius.control),
                      onTap: _saving ? null : () => Navigator.pop(context),
                      child: Container(
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(ForgeRadius.control),
                          color: ForgeColors.forgeSurface,
                          border: Border.all(
                            color: ForgeColors.forgeBorder,
                            width: 1.4,
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: ForgeType.ui(
                            color: _saving
                                ? ForgeColors.forgeBorder
                                : ForgeColors.forgeSlate,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Save — warm gradient primary with a soft glow. Greys out when
                // the name is invalid or nothing has changed; shows a spinner
                // while the update is in flight.
                Expanded(
                  child: _SaveButton(
                    enabled: _canSave,
                    saving: _saving,
                    onTap: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Primary "Save" action for the Edit Profile sheet. Renders three states:
/// the warm amber→rust gradient when actionable, a spinner over that gradient
/// while saving, and a flat greyed-out pill when disabled (invalid name or no
/// changes yet).
class _SaveButton extends StatelessWidget {
  const _SaveButton({
    required this.enabled,
    required this.saving,
    required this.onTap,
  });

  final bool enabled;
  final bool saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Keep the gradient + glow while saving, even though tapping is disabled.
    final active = enabled || saving;
    return Semantics(
      label: 'Save profile',
      button: true,
      enabled: enabled,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(ForgeRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(ForgeRadius.control),
          onTap: enabled ? onTap : null,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ForgeRadius.control),
              color: active ? ForgeColors.ink : ForgeColors.line,
            ),
            child: saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: ForgeColors.forgeCream,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_rounded,
                        color: active
                            ? ForgeColors.forgeCream
                            : ForgeColors.forgeSlate,
                        size: 18,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Save',
                        style: ForgeType.ui(
                          color: active
                              ? ForgeColors.forgeCream
                              : ForgeColors.forgeSlate,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A single row in the "Change photo" source chooser (camera / gallery).
class _PhotoSourceTile extends StatelessWidget {
  const _PhotoSourceTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
        ),
        alignment: Alignment.center,
        child: Icon(icon, color: ForgeColors.forgeRust, size: 19),
      ),
      title: Text(
        label,
        style: ForgeType.ui(
          color: ForgeColors.forgeBlack,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}

/// Premium "About ForgeRoom" modal. A bespoke replacement for Flutter's stock
/// [showAboutDialog]: warm beige surface, a branded gradient app-mark, a
/// version badge, a low-opacity interior-design furniture motif, a three-up
/// feature strip, and the brand's amber→rust action language. Scrolls within a
/// height cap and folds its decorative motif away on narrow screens so it stays
/// intact at large text scales and on small phones.
class _AboutForgeRoomDialog extends StatelessWidget {
  const _AboutForgeRoomDialog({required this.onViewLicenses});

  final VoidCallback onViewLicenses;

  // Slightly darker than forgeSlate so the body copy clears WCAG AA on the
  // warm surface while still reading as a quiet, muted tone.
  static final Color _muted = ForgeColors.forgeBlack.withValues(alpha: 0.7);

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.86;

    return Dialog(
      backgroundColor: ForgeColors.forgeSurface,
      elevation: 0,
      shadowColor: ForgeColors.forgeBlack.withValues(alpha: 0.28),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 440, maxHeight: maxHeight),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(),
                const SizedBox(height: 20),
                _fadeDivider(),
                const SizedBox(height: 18),
                Text(
                  'Multi-modal AI-assisted interior design for Malaysian '
                  'first-time homeowners and students.',
                  style: ForgeType.ui(
                    color: _muted,
                    fontSize: 13.5,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 20),
                _features(),
                const SizedBox(height: 22),
                _actions(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// App-mark + wordmark + version badge, with the furniture motif trailing on
  /// the right. The motif folds away below 330px so the wordmark never collides
  /// with it on small screens or at large text scales.
  Widget _header() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showMotif = constraints.maxWidth > 330;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const ForgeMarkTile(size: 58),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ForgeRoom',
                    style: ForgeType.display(
                      color: ForgeColors.forgeBlack,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 7),
                  // Version badge — small rounded amber pill.
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(ForgeRadius.control),
                      border: Border.all(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.32),
                      ),
                    ),
                    child: Text(
                      'v1.0.0',
                      style: ForgeType.ui(
                        color: ForgeColors.forgeRust,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (showMotif) ...[
              const SizedBox(width: 12),
              _furnitureMotif(),
            ],
          ],
        );
      },
    );
  }

  /// Low-opacity interior-design line motif — armchair, floor lamp, indoor
  /// plant, wall frame — arranged 2×2. Decorative only; hidden from screen
  /// readers.
  Widget _furnitureMotif() {
    Widget glyph(IconData icon) => Icon(
          icon,
          size: 21,
          color: ForgeColors.forgeRust.withValues(alpha: 0.16),
        );
    return ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph(Icons.chair_outlined),
              const SizedBox(width: 9),
              glyph(Icons.light_outlined),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph(Icons.local_florist_outlined),
              const SizedBox(width: 9),
              glyph(Icons.image_outlined),
            ],
          ),
        ],
      ),
    );
  }

  /// Centre-fading hairline divider — softer than a flat rule.
  Widget _fadeDivider() {
    return const Divider();
  }

  /// Three equal-width feature columns on a warm cream card, parted by faint
  /// vertical dividers that stretch to the tallest column.
  Widget _features() {
    Widget divider() => Container(
          width: 1,
          margin: const EdgeInsets.symmetric(vertical: 6),
          color: ForgeColors.forgeBorder,
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
      decoration: BoxDecoration(
        color: ForgeColors.forgeCream,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(
              child: _AboutFeature(
                icon: Icons.layers_outlined,
                title: 'Multi-modal',
                description: 'Combines room photos, dimensions, text and style',
              ),
            ),
            divider(),
            const Expanded(
              child: _AboutFeature(
                icon: Icons.auto_awesome,
                title: 'AI-Assisted',
                description: 'Smart design suggestions tailored to your space',
              ),
            ),
            divider(),
            const Expanded(
              child: _AboutFeature(
                icon: Icons.shopping_bag_outlined,
                title: 'Product\nSuggestions',
                description: 'Furniture and decor\nsuggestions',
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Bottom-right actions: a quiet "View licenses" text button and the primary
  /// caramel→rust "Close" pill.
  Widget _actions(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: onViewLicenses,
          style: TextButton.styleFrom(
            foregroundColor: ForgeColors.forgeRust,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(ForgeRadius.control),
            ),
          ),
          child: Text(
            'View licenses',
            style: ForgeType.ui(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        _AboutCloseButton(onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// A single column in the About dialog's feature strip: an amber icon chip, a
/// bold title, and a short muted caption — all centre-aligned.
class _AboutFeature extends StatelessWidget {
  const _AboutFeature({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: ForgeColors.forgeAmber.withValues(alpha: 0.22),
              ),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: ForgeColors.forgeRust, size: 20),
          ),
          const SizedBox(height: 11),
          Text(
            title,
            textAlign: TextAlign.center,
            style: ForgeType.ui(
              color: ForgeColors.forgeBlack,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            textAlign: TextAlign.center,
            style: ForgeType.ui(
              color: ForgeColors.forgeBlack.withValues(alpha: 0.6),
              fontSize: 10.5,
              height: 1.36,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary "Close" action for the About dialog — the brand's amber→rust
/// gradient pill with a soft glow and cream label.
class _AboutCloseButton extends StatelessWidget {
  const _AboutCloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Close',
      button: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(ForgeRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(ForgeRadius.control),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(ForgeRadius.control),
              color: ForgeColors.ink,
            ),
            child: Text(
              'Close',
              style: ForgeType.ui(
                color: ForgeColors.forgeCream,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet that lets a signed-in email/password user change their password.
/// Requires the current password (verified server-side), a strong new password,
/// and a matching confirmation. Mirrors [_EditProfileSheet]'s look and feel.
class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _showCurrent = false;
  bool _showNext = false;
  bool _showConfirm = false;
  bool _saving = false;

  // Inline errors shown under each field; null means valid/untouched.
  String? _currentError;
  String? _nextError;
  String? _confirmError;

  @override
  void initState() {
    super.initState();
    _current.addListener(_revalidate);
    _next.addListener(_revalidate);
    _confirm.addListener(_revalidate);
  }

  // Refreshes the Update button's enabled state as the user types.
  void _revalidate() => setState(() {});

  @override
  void dispose() {
    _current.removeListener(_revalidate);
    _next.removeListener(_revalidate);
    _confirm.removeListener(_revalidate);
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _validateConfirm(String value) {
    if (value.isEmpty) return 'Re-enter your new password';
    if (value != _next.text) return 'Passwords do not match';
    return null;
  }

  /// The Save button stays tappable whenever a save isn't already in flight.
  /// Full validation (required fields, strength, confirm match, "must differ
  /// from current") runs in [_save] and surfaces as inline field errors — so
  /// the button is never a silent dead-end: tapping an incomplete or invalid
  /// form tells the user exactly what to fix. Mirrors the register and
  /// forgot-password forms, which validate on submit rather than gating.
  bool get _canSave => !_saving;

  Future<void> _save() async {
    // Compute inline errors so a stale/disabled tap still explains itself.
    final currentErr =
        _current.text.isEmpty ? 'Enter your current password' : null;
    final nextErr = validateStrongPassword(_next.text) ??
        (_next.text == _current.text
            ? 'Choose a password different from your current one'
            : null);
    final confirmErr = _validateConfirm(_confirm.text);
    if (currentErr != null || nextErr != null || confirmErr != null) {
      setState(() {
        _currentError = currentErr;
        _nextError = nextErr;
        _confirmError = confirmErr;
      });
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _currentError = null;
      _nextError = null;
      _confirmError = null;
    });
    try {
      await context.read<AuthNotifier>().changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      navigator.pop();
      messenger.showSnackBar(_snack('Password updated'));
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        // Surface a wrong-current-password error on the relevant field;
        // everything else goes on the new-password field.
        final msg = e.message;
        if (msg.toLowerCase().contains('current password')) {
          _currentError = msg;
        } else {
          _nextError = msg;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        _snack('Something went wrong. Please try again.', isError: true),
      );
    }
  }

  SnackBar _snack(String message, {bool isError = false}) {
    return SnackBar(
      backgroundColor:
          isError ? ForgeColors.forgeError : ForgeColors.forgeBlack,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Text(
        message,
        style: ForgeType.ui(color: ForgeColors.forgeCream, fontSize: 13),
      ),
      duration: const Duration(seconds: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: ForgeColors.forgeBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.lock_outline_rounded,
                    color: ForgeColors.forgeRust,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Change password',
                    style: ForgeType.display(
                      color: ForgeColors.forgeBlack,
                      fontSize: 22,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _PasswordField(
              label: 'CURRENT PASSWORD',
              controller: _current,
              obscure: !_showCurrent,
              onToggle: () => setState(() => _showCurrent = !_showCurrent),
              enabled: !_saving,
              error: _currentError,
              autofocus: true,
            ),
            const SizedBox(height: 16),
            _PasswordField(
              label: 'NEW PASSWORD',
              controller: _next,
              obscure: !_showNext,
              onToggle: () => setState(() => _showNext = !_showNext),
              enabled: !_saving,
              error: _nextError,
            ),
            const SizedBox(height: 16),
            _PasswordField(
              label: 'CONFIRM NEW PASSWORD',
              controller: _confirm,
              obscure: !_showConfirm,
              onToggle: () => setState(() => _showConfirm = !_showConfirm),
              enabled: !_saving,
              error: _confirmError,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(ForgeRadius.control),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(ForgeRadius.control),
                      onTap: _saving ? null : () => Navigator.pop(context),
                      child: Container(
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(ForgeRadius.control),
                          color: ForgeColors.forgeSurface,
                          border: Border.all(
                            color: ForgeColors.forgeBorder,
                            width: 1.4,
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: ForgeType.ui(
                            color: _saving
                                ? ForgeColors.forgeBorder
                                : ForgeColors.forgeSlate,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SaveButton(
                    enabled: _canSave,
                    saving: _saving,
                    onTap: _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Confirms a permanent account deletion. Email/password accounts re-enter
/// their password (checked server-side); Google accounts just confirm.
/// Pops `true` once the account is gone and the session is cleared.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({required this.hasPassword});
  final bool hasPassword;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (widget.hasPassword && _password.text.isEmpty) {
      setState(() => _error = 'Enter your password to confirm');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<AuthNotifier>().deleteAccount(
            password: widget.hasPassword ? _password.text : null,
          );
      if (mounted) Navigator.pop(context, true);
    } on AuthException catch (e) {
      if (mounted) setState(() => (_busy = false, _error = e.message));
    } catch (_) {
      if (mounted) {
        setState(() => (_busy = false, _error = 'Something went wrong. Please try again.'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ForgeRadius.card),
      ),
      title: Text(
        'Delete account?',
        style: ForgeType.display(
          color: ForgeColors.forgeBlack,
          fontWeight: FontWeight.w600,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This permanently deletes your account and all your saved designs, '
              'images and feedback. It can\'t be undone.',
              style: ForgeType.ui(color: ForgeColors.forgeSlate, height: 1.45),
            ),
            if (widget.hasPassword) ...[
              const SizedBox(height: 18),
              _PasswordField(
                label: 'PASSWORD',
                controller: _password,
                obscure: !_show,
                onToggle: () => setState(() => _show = !_show),
                enabled: !_busy,
                error: _error,
                autofocus: true,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _delete(),
              ),
            ] else if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: ForgeType.ui(color: ForgeColors.forgeError, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(
            'Cancel',
            style: ForgeType.ui(color: ForgeColors.forgeBlack),
          ),
        ),
        TextButton(
          onPressed: _busy ? null : _delete,
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: ForgeColors.forgeError,
                  ),
                )
              : Text(
                  'Delete',
                  style: ForgeType.ui(
                    color: ForgeColors.forgeError,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ],
    );
  }
}

/// A labelled, obscured password input with a show/hide eye toggle and an
/// optional inline error — used in [_ChangePasswordSheet] and
/// [_DeleteAccountDialog].
class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.label,
    required this.controller,
    required this.obscure,
    required this.onToggle,
    required this.enabled,
    this.error,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure;
  final VoidCallback onToggle;
  final bool enabled;
  final String? error;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The field below carries this name; read it once, not twice.
        ExcludeSemantics(
          child: Text(
            label,
            style: ForgeType.ui(
              color: ForgeColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        // AU: the caps label above isn't tied to the field, so name it (as AuthField does).
        // AY: FieldButton keeps the eye out of the merge, as its own button.
        FieldButton(
          button: IconButton(
            tooltip: obscure ? 'Show password' : 'Hide password',
            icon: Icon(
              obscure ? Icons.visibility : Icons.visibility_off,
              color: ForgeColors.forgeSlate,
              size: 19,
            ),
            onPressed: enabled ? onToggle : null,
          ),
          field: (slot) => MergeSemantics(child: Semantics(
          label: label[0] + label.substring(1).toLowerCase(),
          child: TextField(
          controller: controller,
          enabled: enabled,
          obscureText: obscure,
          autofocus: autofocus,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          style: ForgeType.ui(
            fontSize: 15,
            color: ForgeColors.forgeBlack,
          ),
          decoration: InputDecoration(
            hintText: 'Enter password',
            hintStyle: ForgeType.ui(
              color: ForgeColors.forgeSlate,
              fontSize: 15,
            ),
            errorText: error,
            errorStyle: ForgeType.ui(
              color: ForgeColors.forgeError,
              fontSize: 12,
            ),
            prefixIcon: const Icon(
              Icons.lock_outline_rounded,
              color: ForgeColors.forgeSlate,
              size: 19,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 44,
            ),
            suffixIcon: slot,
            filled: true,
            fillColor: ForgeColors.forgeSurface,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ForgeColors.forgeBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: ForgeColors.forgeBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: ForgeColors.forgeAmber, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: ForgeColors.forgeError, width: 1.2),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide:
                  const BorderSide(color: ForgeColors.forgeError, width: 1.5),
            ),
          ),
        )))),
      ],
    );
  }
}

/// Notification preferences sheet, opened from Preferences → Notifications.
/// A settings surface (not an activity inbox): a title, a one-line intent, and
/// three rounded toggle cards. Notification delivery isn't wired up yet, so the
/// switches hold local UI state and a quiet footer notes they apply to future
/// updates.
class _NotificationPreferencesSheet extends StatefulWidget {
  const _NotificationPreferencesSheet();

  @override
  State<_NotificationPreferencesSheet> createState() =>
      _NotificationPreferencesSheetState();
}

class _NotificationPreferencesSheetState
    extends State<_NotificationPreferencesSheet> {
  // SharedPreferences keys, namespaced like the rest of the app's stored keys.
  static const _kDesignAlerts = 'forge_notif_design_alerts';
  static const _kRecommendationUpdates = 'forge_notif_recommendation_updates';
  static const _kAppUpdates = 'forge_notif_app_updates';

  // Default-on, mirroring how a fresh install would opt the user in. These are
  // overwritten in initState by any previously saved values.
  bool _designAlerts = true;
  bool _recommendationUpdates = true;
  bool _appUpdates = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  /// Loads saved switch values during initialization. Falls back to the
  /// default (on) for any preference the user has never set.
  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _designAlerts = prefs.getBool(_kDesignAlerts) ?? _designAlerts;
      _recommendationUpdates =
          prefs.getBool(_kRecommendationUpdates) ?? _recommendationUpdates;
      _appUpdates = prefs.getBool(_kAppUpdates) ?? _appUpdates;
    });
  }

  /// Reflects the new value in the UI immediately, then persists it so the
  /// choice survives closing the sheet, navigating away, and app restarts.
  Future<void> _setPref(
      NotificationCategory category, bool value, ValueChanged<bool> apply) async {
    final notifications = context.read<NotificationsProvider>();
    // Capture the messenger before the await so we don't use `context` across
    // the async gap.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => apply(value));
    // The provider persists the toggle (same SharedPreferences key) and, when
    // enabling, requests the OS notification permission so the next event can
    // actually be delivered. It returns false only when the user just enabled a
    // category but has denied the OS-level permission — surface that, since the
    // in-app feed will still work but the phone won't show tray notifications.
    final allowed = await notifications.setCategoryEnabled(category, value);
    if (!allowed && mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            "Notifications are turned off for ForgeRoom. You'll still see them "
            "in the app — enable them in your phone's settings for alerts.",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: ForgeColors.forgeBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            // Header: branded icon chip + title and the one-line intent.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    color: ForgeColors.forgeRust,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Notifications',
                        style: ForgeType.display(
                          color: ForgeColors.forgeBlack,
                          fontSize: 22,
                          fontWeight: FontWeight.w400,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Manage how ForgeRoom keeps you informed.',
                        style: ForgeType.ui(
                          color: ForgeColors.forgeSlate,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _NotificationPrefTile(
              icon: Icons.notifications_active_outlined,
              title: 'Design Completion Alerts',
              description: 'Notify me when a design report is generated.',
              value: _designAlerts,
              onChanged: (v) => _setPref(
                NotificationCategory.designCompletion,
                v,
                (x) => _designAlerts = x,
              ),
            ),
            const SizedBox(height: 12),
            _NotificationPrefTile(
              icon: Icons.auto_awesome_outlined,
              title: 'Recommendation Updates',
              description:
                  'Notify me when new design recommendations are available.',
              value: _recommendationUpdates,
              onChanged: (v) => _setPref(
                NotificationCategory.recommendation,
                v,
                (x) => _recommendationUpdates = x,
              ),
            ),
            const SizedBox(height: 12),
            _NotificationPrefTile(
              icon: Icons.rocket_launch_outlined,
              title: 'App Updates',
              description: 'Notify me about new features and improvements.',
              value: _appUpdates,
              onChanged: (v) => _setPref(
                NotificationCategory.appUpdate,
                v,
                (x) => _appUpdates = x,
              ),
            ),
            const SizedBox(height: 20),
            // Footer: these toggles now drive real OS + in-app delivery.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 13,
                  color: ForgeColors.forgeSlate.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Preferences saved. We\'ll only notify you about the '
                    'categories switched on above. On Android, alerts also '
                    'appear in your phone\'s notification tray.',
                    style: ForgeType.ui(
                      color: ForgeColors.forgeSlate,
                      fontSize: 11.5,

                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A single notification-setting card: a branded icon chip, a title + caption,
/// and a Material 3 [Switch] tinted to the ForgeRoom amber→rust palette.
class _NotificationPrefTile extends StatelessWidget {
  const _NotificationPrefTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      decoration: BoxDecoration(
        color: ForgeColors.forgeSurface,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: ForgeColors.forgeRust, size: 19),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: ForgeType.ui(
                    color: ForgeColors.forgeBlack,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: ForgeType.ui(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            onChanged: onChanged,
            // Material 3 switch tinted to the brand palette: a cream thumb on a
            // rust track when on, a quiet bordered track when off.
            thumbColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? ForgeColors.forgeCream
                  : Colors.white,
            ),
            trackColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? ForgeColors.forgeRust
                  : ForgeColors.forgeBorder,
            ),
            trackOutlineColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? Colors.transparent
                  : ForgeColors.forgeSlate.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}


/// Profile → Plan: plan name, usage, upgrade button and recent payments.
class _PlanSection extends StatefulWidget {
  const _PlanSection();

  @override
  State<_PlanSection> createState() => _PlanSectionState();
}

class _PlanSectionState extends State<_PlanSection> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<DesignFlowProvider>().refreshBilling();
    });
  }

  static String _daysLeft(DateTime until) {
    final n = (until.difference(DateTime.now()).inMinutes / 1440).ceil().clamp(0, 999);
    return n == 1 ? '1 day left' : '$n days left';
  }

  static String _status(PaymentEntry p) {
    if (p.source == 'admin') return 'Granted';
    switch (p.status) {
      case 'paid':
        return 'Paid';
      case 'pending':
        return 'Pending';
      case 'failed':
        return 'Failed';
      case 'cancelled':
        return 'Cancelled';
      case 'refunded':
        return 'Refunded';
      default:
        return p.status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final flow = context.watch<DesignFlowProvider>();
    final b = flow.billingState;
    if (b == null) {
      if (!flow.billingFailed) return const SizedBox.shrink(); // still loading
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: _MenuSection(title: 'Plan', items: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            child: Text("Couldn't load your plan.",
                style: ForgeType.ui(fontSize: 14, color: ForgeColors.forgeSlate)),
          ),
          _MenuItem(icon: Icons.refresh_rounded, label: 'Try again', onTap: flow.refreshBilling),
        ]),
      );
    }
    final name = b.isAdmin ? 'Admin' : (b.isPro ? 'Pro' : 'Free');
    final usage = b.isAdmin || b.used == null
        ? null
        : b.isPro
            ? '${b.used} of ${b.quota} used · until ${DateFormat('d MMM').format(b.proUntil!)}'
            : '${b.used} of ${b.quota} used this month';
    final style = ForgeType.ui(color: ForgeColors.forgeBlack, fontSize: 14);
    final soft = ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft);
    // Free gets a plain paper ticket; Pro a burgundy one (design II).
    final freeTicket = b.isPro || b.isAdmin || b.remaining == null || b.quota == null || b.resetsAt == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PassTicket(
              plain: true,
              notchColor: ForgeColors.chalk,
              footer: '${b.planQuota} free designs a month',
              top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text('FREE', style: soft.copyWith(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2)),
                  const Spacer(),
                  Text('Next ${b.planQuota} on ${DateFormat('d MMM').format(b.resetsAt!)}', style: soft),
                ]),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text('${b.remaining}', style: ForgeType.ui(fontSize: 22, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                  Text(' of ${b.quota} designs left', style: soft.copyWith(fontSize: 14)),
                ]),
                const SizedBox(height: 8),
                // The count above says it; a progress bar would make the See plans button read as one.
                ExcludeSemantics(child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: b.quota == 0 ? 0 : b.remaining! / b.quota!,
                    minHeight: 4,
                    color: ForgeColors.inkSoft,
                    backgroundColor: ForgeColors.line,
                  ),
                )),
              ]),
            ),
          );
    final ticket = !b.isPro || b.remaining == null || b.quota == null || b.proUntil == null
        ? freeTicket
        : Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: PassTicket(
              notchColor: ForgeColors.chalk,
              footer: _daysLeft(b.proUntil!),
              footerEnd: 'ForgeRoom Pro',
              top: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  PassTicket.eyebrow('PRO PASS'),
                  const Spacer(),
                  Text('Until ${DateFormat('d MMM').format(b.proUntil!)}', style: PassTicket.soft(13)),
                ]),
                const SizedBox(height: 8),
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text('${b.remaining}', style: ForgeType.display(fontSize: 40, color: ForgeColors.forgeCream)),
                  Text(' of ${b.quota} designs left', style: PassTicket.soft(15)),
                ]),
                const SizedBox(height: 10),
                // The count above says it; a progress bar would make the See plans button read as one.
                ExcludeSemantics(child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: b.quota == 0 ? 0 : b.remaining! / b.quota!,
                    minHeight: 6,
                    color: PassTicket.accent,
                    backgroundColor: ForgeColors.forgeCream.withValues(alpha: 0.18),
                  ),
                )),
              ]),
            ),
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _MenuSection(
        title: 'Plan',
        header: ticket == null
            ? null
            : Semantics(
                button: true,
                label: 'See plans',
                child: GestureDetector(onTap: () => showPaywall(context, b), child: ticket),
              ),
        items: [
          if (ticket == null)
          Container(
            width: double.infinity, // else the card's Column centres it
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: style.copyWith(fontWeight: FontWeight.w600)),
                if (usage != null) ...[
                  const SizedBox(height: 4),
                  Text(usage,
                      style: style.copyWith(color: ForgeColors.forgeSlate)),
                ],
              ],
            ),
          ),
          // Shown when the server lets this account check out (canBuy: Bayarcash set up, and on the sandbox list).
          if (!b.isAdmin && b.canBuy)
            _MenuItem(
              icon: Icons.workspace_premium_outlined,
              label: b.isPro ? 'Buy another pass' : 'Upgrade to Pro',
              onTap: () => showPaywall(context, b),
            ),
          if (!b.isAdmin)
            for (final p in b.payments.take(5))
              Container(
                width: double.infinity, // else the card's Column centres it
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                child: Text(
                  '${DateFormat('d MMM yyyy').format(p.createdAt)} · RM ${p.amount} · ${_status(p)}',
                  style: style.copyWith(
                      color: ForgeColors.forgeSlate, fontSize: 13),
                ),
              ),
          // A paid-by-FPX order: refunds go through support (Terms › ForgeRoom Pro).
          if (!b.isAdmin && b.payments.any((p) => p.source == 'fpx'))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => showSupportMessageSheet(context,
                    topic: 'payment',
                    message:
                        'Refund request for order ${b.payments.firstWhere((p) => p.source == 'fpx').orderNumber}: '),
                child: const Text('Problem with a payment? Request a refund'),
              ),
            ),
        ],
      ),
    );
  }
}
