import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../models/design_report.dart';
import '../providers/auth_notifier.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_bottom_nav.dart';
import '../widgets/particle_field.dart';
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

  @override
  Widget build(BuildContext context) {
    final pages = [
      _HomeFeed(onSwitchTab: (i) => setState(() => _tab = i)),
      const InputScreen(),
      const HistoryScreen(),
      const ProfileScreen(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: ForgeBottomNav(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
      ),
    );
  }
}

class _HomeFeed extends StatefulWidget {
  const _HomeFeed({required this.onSwitchTab});
  final void Function(int) onSwitchTab;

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

  @override
  Widget build(BuildContext context) {
    final name = _firstName(context.watch<AuthNotifier>().userName);
    final history = context.watch<DesignFlowProvider>().history;

    return Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(
            child: ParticleField(
              count: 22,
              color: ForgeColors.forgeAmber,
              maxRadius: 1.6,
              speed: 0.4,
            ),
          ),
        ),
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            ForgeAnimations.fadeInUp(
              _GreetingBlock(greeting: _greeting(), name: name),
            ),
            const SizedBox(height: 18),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 80),
              _HeroCta(
                onTap: () => Navigator.push(
                  context,
                  ForgeAnimations.fadeThrough(const InputScreen()),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 140),
              _QuickStats(history: history),
            ),
            const SizedBox(height: 28),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 200),
              _RecentDesignsSection(
                history: history,
                onSwitchTab: widget.onSwitchTab,
              ),
            ),
            const SizedBox(height: 28),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 260),
              const _StyleInspirationSection(),
            ),
            const SizedBox(height: 28),
            ForgeAnimations.fadeInUp(
              delay: const Duration(milliseconds: 320),
              const _HowItWorks(),
            ),
          ],
        ),
      ],
    );
  }
}

class _GreetingBlock extends StatelessWidget {
  const _GreetingBlock({required this.greeting, required this.name});
  final String greeting;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$greeting,',
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          name,
          style: GoogleFonts.playfairDisplay(
            color: ForgeColors.forgeBlack,
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Ready to design your space?',
          style: GoogleFonts.inter(
            color: ForgeColors.forgeSlate,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}

class _HeroCta extends StatefulWidget {
  const _HeroCta({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_HeroCta> createState() => _HeroCtaState();
}

class _HeroCtaState extends State<_HeroCta>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = Curves.easeInOut.transform(_c.value);
          return Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(
                    const Color(0xFFF59A5C),
                    const Color(0xFFE87A3A),
                    t,
                  )!,
                  Color.lerp(
                    const Color(0xFFE87A3A),
                    ForgeColors.forgeBlack,
                    t,
                  )!,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFE87A3A).withValues(
                    alpha: 0.18 + t * 0.18,
                  ),
                  blurRadius: 26 + t * 14,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 20,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF1A1714),
                    Color(0xFF0E0B09),
                  ],
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFF59A5C), Color(0xFFE87A3A)],
                      ),
                    ),
                    child: const Icon(
                      Icons.auto_awesome,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Start a new design',
                          style: GoogleFonts.inter(
                            color: ForgeColors.forgeCream,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Snap a photo, describe your space, get a plan.',
                          style: GoogleFonts.inter(
                            color: Colors.white.withValues(alpha: 0.65),
                            fontSize: 12.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: ForgeColors.forgeAmber,
                    size: 22,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuickStats extends StatelessWidget {
  const _QuickStats({required this.history});
  final List<DesignReport> history;

  @override
  Widget build(BuildContext context) {
    final total = history.length;
    final uniqueRooms =
        history.map((d) => d.roomType).where((r) => r.isNotEmpty).toSet().length;
    final uniqueStyles =
        history.map((d) => d.style).where((s) => s.isNotEmpty).toSet().length;

    return Row(
      children: [
        Expanded(
          child: _StatTile(
            icon: Icons.dashboard_customize_outlined,
            value: '$total',
            label: total == 1 ? 'Design' : 'Designs',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.weekend_outlined,
            value: '$uniqueRooms',
            label: uniqueRooms == 1 ? 'Room type' : 'Room types',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.palette_outlined,
            value: '$uniqueStyles',
            label: uniqueStyles == 1 ? 'Style' : 'Styles',
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  });
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ForgeColors.forgeBorder),
      ),
      child: Column(
        children: [
          Icon(icon, color: ForgeColors.forgeAmber, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.playfairDisplay(
              color: ForgeColors.forgeBlack,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.inter(
              color: ForgeColors.forgeSlate,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentDesignsSection extends StatelessWidget {
  const _RecentDesignsSection({
    required this.history,
    required this.onSwitchTab,
  });
  final List<DesignReport> history;
  final void Function(int) onSwitchTab;

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const _SectionHeader(
        title: 'Recent designs',
        subtitle: 'Your saved spaces will appear here.',
        action: null,
      );
    }
    final recent = history.take(6).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Recent designs',
          subtitle: null,
          action: 'View all',
          onAction: () => onSwitchTab(2),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 178,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: recent.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _RecentCard(report: recent[i]),
          ),
        ),
      ],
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

    return GestureDetector(
      onTap: () {
        context.read<DesignFlowProvider>().viewReport(report);
        Navigator.push(
          context,
          ForgeAnimations.fadeThrough(const ReportScreen()),
        );
      },
      child: Container(
        width: 200,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ForgeColors.forgeBorder),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 86,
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
                        colors: [Color(0xFF2A2620), Color(0xFF0E0B09)],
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
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      report.roomType.isEmpty ? 'Room' : report.roomType,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeBlack,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.style,
                    style: GoogleFonts.inter(
                      color: ForgeColors.forgeSlate,
                      fontSize: 11.5,
                    ),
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

class _StyleInspirationSection extends StatelessWidget {
  const _StyleInspirationSection();

  static const _styles = [
    ('Minimalist', Color(0xFFE8E2D6), Color(0xFF7C7468)),
    ('Japandi', Color(0xFFD8C9B4), Color(0xFF5C4F3F)),
    ('Industrial', Color(0xFF4A4640), Color(0xFFC8B89E)),
    ('Scandinavian', Color(0xFFF3EEE6), Color(0xFF6B6258)),
    ('Bohemian', Color(0xFFB87A4C), Color(0xFFEFD8B8)),
    ('Modern', Color(0xFF1F1C18), Color(0xFFE4C99A)),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Style inspiration',
          subtitle: 'Tap to start a design in that style.',
          action: null,
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _styles.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.92,
          ),
          itemBuilder: (context, i) {
            final (name, bg, fg) = _styles[i];
            return GestureDetector(
              onTap: () {
                context.read<DesignFlowProvider>().setStyle(name);
                Navigator.push(
                  context,
                  ForgeAnimations.fadeThrough(const InputScreen()),
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [bg, Color.lerp(bg, fg, 0.35)!],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: fg.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                          border: Border.all(color: fg.withValues(alpha: 0.35)),
                        ),
                        child: Icon(
                          Icons.style_outlined,
                          color: fg,
                          size: 14,
                        ),
                      ),
                      Text(
                        name,
                        style: GoogleFonts.inter(
                          color: fg,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = [
    ('Photo your room', 'We analyze the space with a vision model.'),
    ('Describe & measure', 'Add dimensions, style, and what you need.'),
    ('Get a plan', 'Layout, palette, decoration ideas, real products.'),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'How ForgeRoom works',
          subtitle: null,
          action: null,
        ),
        const SizedBox(height: 12),
        ...List.generate(_steps.length, (i) {
          final (title, desc) = _steps[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ForgeColors.forgeBorder),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: ForgeColors.forgeBlack,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: ForgeColors.forgeCream,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.inter(
                            color: ForgeColors.forgeBlack,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          desc,
                          style: GoogleFonts.inter(
                            color: ForgeColors.forgeSlate,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.action,
    this.onAction,
  });
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.playfairDisplay(
                  color: ForgeColors.forgeBlack,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: GoogleFonts.inter(
                    color: ForgeColors.forgeSlate,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Text(
              action!,
              style: GoogleFonts.inter(
                color: ForgeColors.forgeAmber,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}
