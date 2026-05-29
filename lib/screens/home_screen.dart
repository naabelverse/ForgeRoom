import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/design_report.dart';
import '../providers/auth_notifier.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_bottom_nav.dart';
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

  String _initials(String? full) {
    if (full == null || full.trim().isEmpty) return 'U';
    final parts = full.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
  }

  void _goToDesign() => widget.onSwitchTab(2);
  void _goToExplore() => widget.onSwitchTab(1);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final name = _firstName(auth.userName);
    final initials = _initials(auth.userName);
    final history = context.watch<DesignFlowProvider>().history;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        _GreetingRow(
          greeting: _greeting(),
          name: name,
          initials: initials,
          onProfile: () => widget.onSwitchTab(4),
        ),
        const SizedBox(height: 18),
        _HeroCard(onTap: _goToDesign),
        const SizedBox(height: 28),
        _HowItWorks(onTap: _goToDesign),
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
    required this.initials,
    required this.onProfile,
  });
  final String greeting;
  final String name;
  final String initials;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _AvatarChip(initials: initials, onTap: onProfile),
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
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.fraunces(
                  color: ForgeColors.forgeBlack,
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _BellButton(onTap: () => _showNotificationsSheet(context)),
      ],
    );
  }
}

void _showNotificationsSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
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
                      style: GoogleFonts.fraunces(
                        color: ForgeColors.forgeBlack,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: ForgeColors.forgeSlate,
                      textStyle: GoogleFonts.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Close'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 18,
                ),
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
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _AvatarChip extends StatelessWidget {
  const _AvatarChip({required this.initials, required this.onTap});
  final String initials;
  final VoidCallback onTap;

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
          child: Container(
            width: 46,
            height: 46,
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
                fontSize: 15,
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

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: ClipRRect(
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
                  'assets/images/hero_collage_1.jpg',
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
                        Colors.black.withValues(alpha: 0.05),
                        Colors.black.withValues(alpha: 0.55),
                      ],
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
                        style: GoogleFonts.playfairDisplay(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.w600,
                          height: 1.05,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Start new design',
                              style: GoogleFonts.inter(
                                color: ForgeColors.forgeBlack,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: ForgeColors.forgeBlack,
                              size: 16,
                            ),
                          ],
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

class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.onTap});
  final VoidCallback onTap;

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
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _StepCard(
                  step: '1',
                  icon: Icons.photo_camera_outlined,
                  label: 'Snap your\nroom',
                  onTap: onTap,
                ),
              ),
              const _ChevronDivider(),
              Expanded(
                child: _StepCard(
                  step: '2',
                  icon: Icons.tune_rounded,
                  label: 'Set your\nstyle',
                  onTap: onTap,
                ),
              ),
              const _ChevronDivider(),
              Expanded(
                child: _StepCard(
                  step: '3',
                  icon: Icons.auto_awesome,
                  label: 'Get your\ndesign',
                  onTap: onTap,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final String step;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ForgeColors.forgeBorder),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ForgeColors.forgeSurface,
                    border: Border.all(color: ForgeColors.forgeBorder),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    step,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeSlate,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ForgeColors.forgeAmber.withValues(alpha: 0.14),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: ForgeColors.forgeRust, size: 18),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    label,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeBlack,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChevronDivider extends StatelessWidget {
  const _ChevronDivider();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 16,
      child: Center(
        child: Icon(
          Icons.chevron_right_rounded,
          color: ForgeColors.forgeSlate,
          size: 18,
        ),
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
