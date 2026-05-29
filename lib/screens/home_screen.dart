import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/design_report.dart';
import '../providers/auth_notifier.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_bottom_nav.dart';
import '../widgets/profile_avatar.dart';
import 'explore_screen.dart';
import 'history_screen.dart';
import 'input_screen.dart';
import 'profile_screen.dart';
import 'report_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  // One scroll controller per scrollable tab, keyed by tab index. Index 2 (the
  // design "+" tab) has no scrollable feed, so it is intentionally absent. Held
  // here in the shell so re-tapping the active tab can scroll its feed to top.
  final Map<int, ScrollController> _scrollControllers = {
    0: ScrollController(),
    1: ScrollController(),
    3: ScrollController(),
    4: ScrollController(),
  };

  @override
  void dispose() {
    for (final c in _scrollControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _setTab(int i) => setState(() => _tab = i);

  /// Bottom-nav tap handler. Re-tapping the already-active tab scrolls its feed
  /// back to the top; tapping any other tab switches to it as normal.
  void _onNavTap(int i) {
    if (i != _tab) {
      _setTab(i);
      return;
    }
    // Re-tapping the already-active tab. The design "+" tab (index 2) shows an
    // X while active — treat that as "close design" and return Home. Every
    // other tab scrolls its feed back to the top.
    if (i == 2) {
      _closeDesign();
      return;
    }
    final controller = _scrollControllers[i];
    if (controller != null && controller.hasClients) {
      controller.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// Closes the Design page and returns to Home (tab 0), discarding any in-flight
  /// design input. Prompts first when there is unsaved work to lose; switching
  /// to tab 0 also makes Home the active item in the bottom nav.
  Future<void> _closeDesign() async {
    final flow = context.read<DesignFlowProvider>();
    if (flow.hasUnsavedInput) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Leave this design?',
            style: GoogleFonts.playfairDisplay(
              color: ForgeColors.forgeBlack,
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Your progress will be lost if you leave now.',
            style: GoogleFonts.fraunces(
              color: ForgeColors.forgeSlate,
              fontStyle: FontStyle.italic,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Keep editing',
                style: GoogleFonts.inter(color: ForgeColors.forgeBlack),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'Leave',
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeError,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
      if (leave != true) return;
    }
    if (!mounted) return;
    flow.reset();
    _setTab(0);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _HomeFeed(
        onSwitchTab: _setTab,
        scrollController: _scrollControllers[0],
      ),
      ExploreScreen(
        scrollController: _scrollControllers[1],
        onStartDesign: ({String? style, String? roomType}) {
          final flow = context.read<DesignFlowProvider>();
          if (style != null) flow.setStyle(style);
          if (roomType != null) flow.setRoomType(roomType);
          _setTab(2);
        },
      ),
      const InputScreen(),
      HistoryScreen(
        onStartDesign: () => _setTab(2),
        scrollController: _scrollControllers[3],
      ),
      ProfileScreen(scrollController: _scrollControllers[4]),
    ];
    return Scaffold(
      backgroundColor: ForgeColors.forgeSurface,
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: ForgeBottomNav(
        currentIndex: _tab,
        onTap: _onNavTap,
      ),
    );
  }
}

class _HomeFeed extends StatefulWidget {
  const _HomeFeed({required this.onSwitchTab, this.scrollController});
  final void Function(int) onSwitchTab;
  final ScrollController? scrollController;

  @override
  State<_HomeFeed> createState() => _HomeFeedState();
}

class _HomeFeedState extends State<_HomeFeed> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DesignFlowProvider>().loadHistory();
    });
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  String _firstName(String? full) {
    if (full == null || full.trim().isEmpty) return 'there';
    return full.trim().split(' ').first;
  }

  void _goToDesign() => widget.onSwitchTab(2);
  void _goToExplore() => widget.onSwitchTab(1);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final name = _firstName(auth.userName);
    final fullName = auth.userName ?? '';
    final avatarUrl = auth.userAvatarUrl;
    final history = context.watch<DesignFlowProvider>().history;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        _GreetingRow(
          greeting: _greeting(),
          name: name,
          fullName: fullName,
          avatarUrl: avatarUrl,
          onProfile: () => widget.onSwitchTab(4),
          onOpenHistory: () => widget.onSwitchTab(3),
        ),
        const SizedBox(height: 18),
        _HeroCard(onTap: _goToDesign),
        const SizedBox(height: 28),
        const _HowItWorks(),
        const SizedBox(height: 28),
        _StyleMoods(onExploreAll: _goToExplore),
        const SizedBox(height: 26),
        _RecentDesigns(
          history: history,
          onSeeAll: () => widget.onSwitchTab(3),
        ),
      ],
    );
  }
}

class _GreetingRow extends StatelessWidget {
  const _GreetingRow({
    required this.greeting,
    required this.name,
    required this.fullName,
    required this.onProfile,
    required this.onOpenHistory,
    this.avatarUrl,
  });
  final String greeting;
  final String name;
  final String fullName;
  final VoidCallback onProfile;
  final VoidCallback onOpenHistory;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _AvatarChip(name: fullName, avatarUrl: avatarUrl, onTap: onProfile),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                greeting,
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeSlate,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.fraunces(
                  color: ForgeColors.forgeBlack,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _BellButton(
          onTap: () =>
              _showNotificationsSheet(context, onOpenHistory: onOpenHistory),
        ),
      ],
    );
  }
}

void _showNotificationsSheet(
  BuildContext context, {
  required VoidCallback onOpenHistory,
}) {
  // Notifications mirror real activity: every finished design in the user's
  // history surfaces here as a "design ready" item, newest first. When there
  // is nothing yet we fall back to the calm "all caught up" empty state.
  final designs = [...context.read<DesignFlowProvider>().history]..sort((a, b) {
      final ad = a.createdAt;
      final bd = b.createdAt;
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1;
      if (bd == null) return -1;
      return bd.compareTo(ad);
    });
  final recent = designs.take(12).toList();

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final maxListHeight = MediaQuery.of(ctx).size.height * 0.5;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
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
                      Icons.notifications_none_rounded,
                      color: ForgeColors.forgeRust,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Notifications',
                      style: GoogleFonts.dmSerifDisplay(
                        color: ForgeColors.forgeBlack,
                        fontSize: 22,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (recent.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${recent.length}',
                        style: GoogleFonts.inter(
                          color: ForgeColors.forgeRust,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              if (recent.isEmpty)
                _notificationsEmptyState()
              else
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxListHeight),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    itemCount: recent.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _NotificationTile(
                      report: recent[i],
                      onTap: () {
                        Navigator.of(ctx).pop();
                        onOpenHistory();
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// Calm empty state shown when the user has no finished designs yet.
Widget _notificationsEmptyState() {
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
    decoration: BoxDecoration(
      color: ForgeColors.forgeSurface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: ForgeColors.forgeBorder),
    ),
    child: Column(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.check_rounded,
            color: ForgeColors.forgeRust,
            size: 22,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          "You're all caught up",
          style: GoogleFonts.fraunces(
            color: ForgeColors.forgeBlack,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "We'll ping you when a design finishes or new inspiration drops.",
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

/// Compact relative time for notification rows (e.g. "Just now", "3 min ago",
/// "Yesterday", or a short date for older items).
String _notifTime(DateTime? dt) {
  if (dt == null) return '';
  final now = DateTime.now();
  final diff = now.difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) {
    final h = diff.inHours;
    return '$h hour${h == 1 ? '' : 's'} ago';
  }
  final d = diff.inDays;
  if (d == 1) return 'Yesterday';
  if (d < 7) return '$d days ago';
  return '${dt.day}/${dt.month}/${dt.year}';
}

String _notifSubtitle(DesignReport r) {
  final parts = <String>[
    if (r.roomType.isNotEmpty) r.roomType,
    if (r.style.isNotEmpty) r.style,
  ];
  final left = parts.join(' · ');
  final when = _notifTime(r.createdAt);
  if (when.isEmpty) return left;
  return left.isEmpty ? when : '$left · $when';
}

/// A single notification row: a finished design the user can tap to open in
/// their History.
class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.report, required this.onTap});
  final DesignReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final thumb = report.generatedImageUrl;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ForgeColors.forgeSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                ),
                alignment: Alignment.center,
                clipBehavior: Clip.antiAlias,
                child: (thumb == null || thumb.isEmpty)
                    ? const Icon(
                        Icons.auto_awesome_rounded,
                        color: ForgeColors.forgeRust,
                        size: 20,
                      )
                    : Image.network(
                        thumb,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.auto_awesome_rounded,
                          color: ForgeColors.forgeRust,
                          size: 20,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title.isEmpty
                          ? 'Your design is ready'
                          : '${report.title} is ready',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: ForgeColors.forgeBlack,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _notifSubtitle(report),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: ForgeColors.forgeSlate,
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 12,
                color: ForgeColors.forgeSlate.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarChip extends StatelessWidget {
  const _AvatarChip({
    required this.name,
    required this.onTap,
    this.avatarUrl,
  });
  final String name;
  final VoidCallback onTap;
  final String? avatarUrl;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Open profile',
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: ProfileAvatar(
            size: 46,
            name: name,
            avatarUrl: avatarUrl,
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
        ),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Open notifications',
      button: true,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: ForgeColors.forgeBorder),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.notifications_none_rounded,
              color: ForgeColors.forgeBlack,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }
}

/// Home hero. The card itself is decorative and intentionally NOT tappable —
/// only the "Start new design" button starts the flow, so an accidental tap on
/// the artwork never pulls the user into the design screen.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: 240,
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: ForgeColors.forgeBlack.withValues(alpha: 0.10),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/hero_unsplash.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFEFE7D6), Color(0xFFD8C9B4)],
                  ),
                ),
              ),
            ),
            // Legibility scrim: darker and weighted toward the bottom so the
            // headline and button stay readable over any background image.
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.10),
                    Colors.black.withValues(alpha: 0.30),
                    Colors.black.withValues(alpha: 0.70),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: ForgeColors.forgeRust,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'AI Designer',
                          style: GoogleFonts.inter(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Design your\nperfect room.',
                    style: GoogleFonts.dmSerifDisplay(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w400,
                      height: 1.04,
                      letterSpacing: -0.3,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 12,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // The only interactive element in the hero.
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _StartDesignButton(onTap: onTap),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The sole tappable control in the hero card. Carries a drop shadow and ink
/// ripple so it clearly reads as the primary action.
class _StartDesignButton extends StatelessWidget {
  const _StartDesignButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Start new design',
      button: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        elevation: 12,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          splashColor: ForgeColors.forgeRust.withValues(alpha: 0.14),
          highlightColor: ForgeColors.forgeRust.withValues(alpha: 0.07),
          child: Padding(
            // Slightly tighter on the right so the circular arrow chip nests
            // with an even visual margin, keeping the pill balanced.
            padding: const EdgeInsets.fromLTRB(22, 7, 7, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Start new design',
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeBlack,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeRust,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 18,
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

/// Static "How it works" guideline. Purely informational — nothing here is
/// tappable; it simply orients the user to the three-step flow.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'How it works',
          style: GoogleFonts.fraunces(
            color: ForgeColors.forgeBlack,
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Three simple steps to your new room',
          style: GoogleFonts.fraunces(
            color: ForgeColors.forgeSlate,
            fontSize: 13,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ForgeColors.forgeBorder),
            boxShadow: [
              BoxShadow(
                color: ForgeColors.forgeBlack.withValues(alpha: 0.04),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Column(
            children: [
              _StepRow(
                step: '01',
                icon: Icons.photo_camera_outlined,
                title: 'Snap your room',
                caption: 'Take a photo of the space you want to transform.',
              ),
              _StepRow(
                step: '02',
                icon: Icons.tune_rounded,
                title: 'Set your style',
                caption: 'Choose a look and tell us the vibe you love.',
              ),
              _StepRow(
                step: '03',
                icon: Icons.auto_awesome,
                title: 'Get your design',
                caption: 'Our AI returns a styled room in seconds.',
                isLast: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One step in the vertical "how it works" timeline. The leading icon medallion
/// is joined to the next step by a thin connector line (suppressed on the last
/// step). Purely informational — not interactive.
class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.icon,
    required this.title,
    required this.caption,
    this.isLast = false,
  });
  final String step;
  final IconData icon;
  final String title;
  final String caption;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Leading rail: icon medallion + connector line down to the next step.
          Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ForgeColors.forgeAmber.withValues(alpha: 0.12),
                  border: Border.all(
                    color: ForgeColors.forgeAmber.withValues(alpha: 0.3),
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: ForgeColors.forgeRust, size: 21),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: ForgeColors.forgeBorder,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 2, bottom: isLast ? 14 : 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeRust,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    title,
                    style: GoogleFonts.fraunces(
                      color: ForgeColors.forgeBlack,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    caption,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeSlate,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Mood {
  const _Mood({
    required this.title,
    required this.subtitle,
    required this.image,
  });
  final String title;
  final String subtitle;
  final String image;
}

class _StyleMoods extends StatefulWidget {
  const _StyleMoods({required this.onExploreAll});
  final VoidCallback onExploreAll;

  @override
  State<_StyleMoods> createState() => _StyleMoodsState();
}

class _StyleMoodsState extends State<_StyleMoods> {
  int _selected = 0;

  static const _moods = <_Mood>[
    _Mood(
      title: 'Japandi',
      subtitle: 'Calm & minimal',
      image: 'assets/images/landing_bg.jpg',
    ),
    _Mood(
      title: 'Boho',
      subtitle: 'Warm & textured',
      image: 'assets/images/hero_collage_1.jpg',
    ),
    _Mood(
      title: 'Scandi',
      subtitle: 'Bright & airy',
      image: 'assets/images/hero_collage_2.jpg',
    ),
    _Mood(
      title: 'Modern',
      subtitle: 'Bold & clean',
      image: 'assets/images/hero_collage_3.jpg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Style moods',
          actionLabel: 'Explore all',
          onAction: widget.onExploreAll,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildCard(0)),
            const SizedBox(width: 12),
            Expanded(child: _buildCard(1)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildCard(2)),
            const SizedBox(width: 12),
            Expanded(child: _buildCard(3)),
          ],
        ),
      ],
    );
  }

  Widget _buildCard(int index) {
    return _MoodCard(
      mood: _moods[index],
      selected: _selected == index,
      onTap: () => setState(() => _selected = index),
    );
  }
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({
    required this.mood,
    required this.selected,
    required this.onTap,
  });
  final _Mood mood;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 138,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  mood.image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFEFE7D6), Color(0xFFD8C9B4)],
                      ),
                    ),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.65),
                      ],
                      stops: const [0.45, 1.0],
                    ),
                  ),
                ),
                if (selected)
                  const Positioned(
                    top: 8,
                    right: 8,
                    child: _MoodCheckBadge(),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 10,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        mood.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.fraunces(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mood.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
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

class _MoodCheckBadge extends StatelessWidget {
  const _MoodCheckBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.check_rounded,
        color: ForgeColors.forgeRust,
        size: 14,
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            style: GoogleFonts.fraunces(
              color: ForgeColors.forgeBlack,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
            ),
          ),
        ),
        if (actionLabel != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Text(
                actionLabel!,
                style: GoogleFonts.inter(
                  color: ForgeColors.forgeRust,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentDesigns extends StatelessWidget {
  const _RecentDesigns({required this.history, required this.onSeeAll});
  final List<DesignReport> history;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Recent designs',
          actionLabel: history.isEmpty ? null : 'See all',
          onAction: history.isEmpty ? null : onSeeAll,
        ),
        const SizedBox(height: 12),
        if (history.isEmpty)
          const _RecentEmpty()
        else
          SizedBox(
            height: 196,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: history.take(6).length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _RecentCard(report: history[i]),
            ),
          ),
      ],
    );
  }
}

class _RecentEmpty extends StatelessWidget {
  const _RecentEmpty();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.dashboard_outlined,
              color: ForgeColors.forgeRust,
              size: 22,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Nothing saved yet',
            style: GoogleFonts.playfairDisplay(
              color: ForgeColors.forgeBlack,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Your saved spaces will appear here.',
            style: GoogleFonts.fraunces(
              color: ForgeColors.forgeSlate,
              fontSize: 12.5,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.report});
  final DesignReport report;

  @override
  Widget build(BuildContext context) {
    final paletteColors = report.colorPalette
        .take(4)
        .map((c) => c.color)
        .toList(growable: false);

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          context.read<DesignFlowProvider>().viewReport(report);
          Navigator.push(
            context,
            ForgeAnimations.fadeThrough(const ReportScreen()),
          );
        },
        child: Container(
          width: 210,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 96,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  gradient: paletteColors.length >= 2
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: paletteColors,
                        )
                      : const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFEFE7D6),
                            Color(0xFFD8C9B4),
                          ],
                        ),
                ),
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        report.roomType.isEmpty ? 'Room' : report.roomType,
                        style: GoogleFonts.inter(
                          color: ForgeColors.forgeBlack,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.playfairDisplay(
                        color: ForgeColors.forgeBlack,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: ForgeColors.forgeAmber,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            report.style.isEmpty ? 'Custom' : report.style,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.fraunces(
                              color: ForgeColors.forgeSlate,
                              fontSize: 11.5,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
