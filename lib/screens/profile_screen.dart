import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/auth_notifier.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../utils/validators.dart';
import '../widgets/editorial_header.dart';
import '../widgets/profile_avatar.dart';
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
                email: user?.email ?? '',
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _EditProfileSheet(
        initialName: currentName,
        initialAvatarUrl: currentAvatarUrl,
        isGoogleUser: isGoogleUser,
      ),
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
    required this.onEdit,
    this.avatarUrl,
  });
  final String name;
  final String email;
  final VoidCallback onEdit;
  final String? avatarUrl;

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
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Avatar — Google photo / custom upload when present, otherwise the
          // shared initials avatar. Same widget the home screen uses, so the
          // two screens read as one product.
          ProfileAvatar(
            size: 62,
            name: name,
            avatarUrl: avatarUrl,
            border: Border.all(color: ForgeColors.forgeBorder),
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
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  ForgeColors.forgeAmber.withValues(alpha: 0.22),
                  ForgeColors.forgeAmber.withValues(alpha: 0.10),
                ],
              ),
              border: Border.all(
                color: ForgeColors.forgeAmber.withValues(alpha: 0.40),
              ),
              boxShadow: [
                BoxShadow(
                  color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.edit_outlined,
                  color: ForgeColors.forgeRust,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Text(
                  'Edit',
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeRust,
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
      return (v == null || v.trim().isEmpty) ? 'Enter your name' : null;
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
      backgroundColor: isError ? ForgeColors.forgeError : ForgeColors.forgeBlack,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Text(
        message,
        style: GoogleFonts.inter(color: ForgeColors.forgeCream, fontSize: 13),
      ),
      duration: const Duration(seconds: 2),
    );
  }

  Widget _avatarPreview() {
    if (_pickedBytes != null) {
      return Image.memory(_pickedBytes!, width: 92, height: 92, fit: BoxFit.cover);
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
        style: GoogleFonts.fraunces(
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
                    style: GoogleFonts.dmSerifDisplay(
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
                    boxShadow: [
                      BoxShadow(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.22),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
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
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: _saving ? null : _onChangePhoto,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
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
                          style: GoogleFonts.inter(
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
              'NAME',
              style: GoogleFonts.inter(
                color: ForgeColors.forgeSlate,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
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
              style: GoogleFonts.inter(
                fontSize: 15,
                color: ForgeColors.forgeBlack,
              ),
              decoration: InputDecoration(
                hintText: 'Your name',
                hintStyle: GoogleFonts.inter(
                  color: ForgeColors.forgeSlate,
                  fontSize: 15,
                ),
                errorText: _nameError,
                errorStyle: GoogleFonts.inter(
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
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                // Cancel — quiet secondary action that recedes.
                Expanded(
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _saving ? null : () => Navigator.pop(context),
                      child: Container(
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: ForgeColors.forgeSurface,
                          border: Border.all(
                            color: ForgeColors.forgeBorder,
                            width: 1.4,
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.inter(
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
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: enabled ? onTap : null,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: active
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [ForgeColors.forgeAmber, ForgeColors.forgeRust],
                    )
                  : null,
              color: active ? null : ForgeColors.forgeBorder.withValues(alpha: 0.6),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: ForgeColors.forgeRust.withValues(alpha: 0.32),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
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
                        style: GoogleFonts.inter(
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
        style: GoogleFonts.inter(
          color: ForgeColors.forgeBlack,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      onTap: onTap,
    );
  }
}
