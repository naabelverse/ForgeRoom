import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/design_report.dart';
import '../providers/auth_notifier.dart';
import '../providers/design_flow_provider.dart';
import '../providers/notifications_provider.dart';
import '../services/hidden_styles.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/color_swatch.dart';
import '../widgets/forge_bottom_nav.dart';
import '../widgets/notifications_sheet.dart';
import '../widgets/profile_avatar.dart';
import 'explore_screen.dart';
import 'history_screen.dart';
import 'input_screen.dart';
import 'loading_screen.dart';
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

  // AO (runs 6, 17, 21): Wait at Home leaves the loading screen while the
  // design keeps going. A banner shows it here until it is opened.
  late final DesignFlowProvider _flow = context.read<DesignFlowProvider>();
  bool _waiting = false;
  bool _surprise = false; // Home's Surprise card: Explore opens the wheel
  String? _banner; // the banner shown now: 'running', 'done' or 'failed'

  @override
  void initState() {
    super.initState();
    _flow.addListener(_onFlow);
  }

  @override
  void dispose() {
    _flow.removeListener(_onFlow);
    for (final c in _scrollControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _setTab(int i, {bool surprise = false}) {
    // The form belongs to the design in the banner: open that instead.
    if (i == 2 && _banner != null) return _openPending();
    setState(() {
      _tab = i;
      _surprise = surprise;
    });
  }

  void _resultLeft() {
    _flow.reset();
    _setTab(0);
  }

  void _waitAtHome() {
    _waiting = true;
    _setTab(0);
    _onFlow();
  }

  void _onFlow() {
    if (!_waiting || !mounted) return;
    final kind = _flow.isRunning
        ? 'running'
        : _flow.stage == DesignFlowStage.done
            ? 'done'
            : _flow.stage == DesignFlowStage.idle
                ? null
                : 'failed';
    if (kind != 'running') _waiting = false;
    if (kind == 'done') context.read<NotificationsProvider>().onDesignComplete(_flow.report);
    _showBanner(kind);
  }

  void _showBanner(String? kind) {
    if (kind == _banner) return;
    _banner = kind;
    final m = ScaffoldMessenger.of(context)..hideCurrentMaterialBanner();
    if (kind == null) return;
    final (text, action) = switch (kind) {
      'running' => ('Your design is being made.', 'View'),
      'done' => ('Your design is ready.', 'Open'),
      _ => ('The design did not finish.', 'See why'),
    };
    m.showMaterialBanner(MaterialBanner(
      backgroundColor: ForgeColors.paper,
      content: Text(text, style: ForgeType.ui(fontSize: 15, color: ForgeColors.ink)),
      actions: [
        TextButton(
          onPressed: _openPending,
          style: TextButton.styleFrom(foregroundColor: ForgeColors.clay, minimumSize: const Size(48, 48)),
          child: Text(action),
        ),
      ],
    ));
  }

  void _openPending() {
    final kind = _banner;
    _waiting = false;
    _showBanner(null);
    final nav = Navigator.of(context);
    if (kind == 'done') {
      nav.push(ForgeAnimations.fadeThrough(ReportScreen(onLeft: _resultLeft)));
    } else {
      // Still running: back to the steps. Failed: the steps screen shows why,
      // and its "Back to the form" lands on the form.
      if (kind == 'failed') setState(() => _tab = 2);
      nav.push(ForgeAnimations.fadeThrough(LoadingScreen(onResultLeft: _resultLeft, onWaitAtHome: _waitAtHome)));
    }
  }

  /// Bottom-nav tap handler. Re-tapping the already-active tab scrolls its feed
  /// back to the top; tapping any other tab switches to it as normal.
  void _onNavTap(int i) {
    if (i != _tab) {
      _setTab(i);
      return;
    }
    // The design tab shows an X while active: re-tapping it closes the design.
    if (i == 2) {
      _closeDesign();
      return;
    }
    final controller = _scrollControllers[i];
    if (controller != null && controller.hasClients) {
      controller.animateTo(0, duration: ForgeMotion.page, curve: ForgeMotion.easeOut);
    }
  }

  /// Closes the Design page and returns to Home (tab 0), discarding any in-flight
  /// design input. Prompts first when there is unsaved work to lose.
  Future<void> _closeDesign() async {
    final flow = context.read<DesignFlowProvider>();
    if (flow.hasUnsavedInput) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Leave this design?'),
          content: const Text('Your photo and choices will be cleared.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: TextButton.styleFrom(foregroundColor: ForgeColors.ink),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: ForgeColors.danger),
              child: const Text('Leave'),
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
        onSurprise: () => _setTab(1, surprise: true),
        scrollController: _scrollControllers[0],
      ),
      ExploreScreen(
        scrollController: _scrollControllers[1],
        openSurprise: _surprise,
        onStartDesign: ({String? style, String? roomType, String? description, String? mood}) {
          final flow = context.read<DesignFlowProvider>();
          if (style != null) flow.setStyle(style);
          if (roomType != null) flow.setRoomType(roomType);
          if (description != null) flow.setDescription(description);
          if (mood != null) flow.setMood(mood);
          _setTab(2);
        },
      ),
      // Leaving a result goes Home; switching tab drops the form's fields.
      InputScreen(
        onClose: _closeDesign,
        keyboardOpen: MediaQuery.viewInsetsOf(context).bottom > 0,
        onResultLeft: _resultLeft,
        onWaitAtHome: _waitAtHome,
      ),
      HistoryScreen(onStartDesign: () => _setTab(2), scrollController: _scrollControllers[3]),
      ProfileScreen(scrollController: _scrollControllers[4]),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AnimatedSwitcher(
          duration: ForgeMotion.fast,
          child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
        ),
      ),
      // The design form draws its own pill (close + Generate) in the nav's place.
      bottomNavigationBar: _tab == 2 ? null : ForgeBottomNav(currentIndex: _tab, onTap: _onNavTap),
    );
  }
}

class _HomeFeed extends StatefulWidget {
  const _HomeFeed({required this.onSwitchTab, required this.onSurprise, this.scrollController});
  final void Function(int) onSwitchTab;
  final VoidCallback onSurprise;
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

  void _startWithStyle(String style) {
    context.read<DesignFlowProvider>().setStyle(style);
    widget.onSwitchTab(2);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthNotifier>();
    final history = context.watch<DesignFlowProvider>().history;

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.md, ForgeSpace.gutter, ForgeSpace.xxl),
      children: [
        _GreetingRow(
          greeting: _greeting(),
          name: _firstName(auth.userName),
          fullName: auth.userName ?? '',
          avatarUrl: auth.userAvatarUrl,
          onProfile: () => widget.onSwitchTab(4),
          onOpenHistory: () => widget.onSwitchTab(3),
        ),
        const SizedBox(height: ForgeSpace.xl),
        _StartPanel(onStart: () => widget.onSwitchTab(2)),
        ListenableBuilder(
          listenable: HiddenStyles.instance,
          builder: (context, _) => ExploreScreen.canSurprise
              ? Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: _SurpriseCard(onTap: widget.onSurprise),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: ForgeSpace.xxl),
        _Header(title: 'Pick a style', action: 'See all', onAction: () => widget.onSwitchTab(1)),
        const SizedBox(height: ForgeSpace.md),
        _StyleShelf(onPick: _startWithStyle),
        const SizedBox(height: ForgeSpace.xxl),
        _Header(
          title: 'Recent designs',
          action: history.isEmpty ? null : 'See all',
          onAction: () => widget.onSwitchTab(3),
        ),
        const SizedBox(height: ForgeSpace.md),
        if (history.isEmpty)
          _RecentEmpty(onStart: () => widget.onSwitchTab(2))
        else
          SizedBox(
            height: 236,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: history.take(6).length,
              separatorBuilder: (_, __) => const SizedBox(width: ForgeSpace.md),
              itemBuilder: (_, i) => _RecentCard(report: history[i]),
            ),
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
    final unread = context.watch<NotificationsProvider>().unreadCount();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting, style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft)),
              const SizedBox(height: 2),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ForgeType.display(fontSize: 26, height: 1.1, color: ForgeColors.ink)),
            ],
          ),
        ),
        IconButton(
          tooltip: unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
          onPressed: () => showNotificationsSheet(context, onOpenHistory: onOpenHistory),
          style: IconButton.styleFrom(backgroundColor: ForgeColors.paper, side: const BorderSide(color: ForgeColors.line), fixedSize: const Size(44, 44), minimumSize: const Size(44, 44)),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: ForgeColors.clay,
            label: Text(unread > 9 ? '9+' : '$unread'),
            child: const Icon(Icons.notifications_none_rounded, size: 21),
          ),
        ),
        const SizedBox(width: ForgeSpace.sm),
        Semantics(
          label: 'Open profile',
          button: true,
          child: Pressable(
            onTap: onProfile,
            child: ProfileAvatar(size: 44, name: fullName, avatarUrl: avatarUrl),
          ),
        ),
      ],
    );
  }
}
/// The first thing on Home: a real room photo with the palette pulled from
/// it, then the one primary action.
class _StartPanel extends StatelessWidget {
  const _StartPanel({required this.onStart});
  final VoidCallback onStart;

  static const _palette = [Color(0xFFD0642E), Color(0xFFC9A04A), Color(0xFF2F5A3B)];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 300,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/hero_collage_2.jpg',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, 0.45),
                  semanticLabel: 'A living room with an orange armchair, rattan sideboard and plants',
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
                    decoration: BoxDecoration(color: ForgeColors.paper.withValues(alpha: 0.95), borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (i, c) in _palette.indexed)
                          Padding(
                            padding: EdgeInsets.only(right: i == _palette.length - 1 ? 8 : 0),
                            child: Align(
                              widthFactor: i == _palette.length - 1 ? 1 : 0.6,
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: ForgeColors.paper, width: 2), boxShadow: [BoxShadow(color: ForgeColors.ink.withValues(alpha: 0.22), spreadRadius: 1)]),
                              ),
                            ),
                          ),
                        Text('Mid-Century palette', style: ForgeType.ui(fontSize: 13, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('Your room, redesigned from one photo.', style: ForgeType.display(fontSize: 30, height: 1.14, letterSpacing: -0.3, color: ForgeColors.ink)),
        const SizedBox(height: 10),
        Text(
          'A layout, a palette and IKEA pieces that fit the space you already have.',
          style: ForgeType.ui(fontSize: 15, height: 1.5, color: ForgeColors.inkSoft),
        ),
        const SizedBox(height: ForgeSpace.lg),
        Pressable(
          child: FilledButton.icon(
            onPressed: onStart,
            style: FilledButton.styleFrom(backgroundColor: ForgeColors.clay, foregroundColor: ForgeColors.forgeCream),
            icon: const Icon(Icons.photo_camera_outlined, size: 20),
            label: const Text('Start a design'),
          ),
        ),
      ],
    );
  }
}
/// Tells people about Explore's Surprise wheel: three style photos with a
/// "?", then a button that opens Explore with the wheel already up.
class _SurpriseCard extends StatelessWidget {
  const _SurpriseCard({required this.onTap});
  final VoidCallback onTap;

  static const _thumbs = [
    ('assets/images/landing_bg.jpg', 0.0, 12.0, -10.0),
    ('assets/images/hero_collage_3.jpg', 44.0, 14.0, 9.0),
    ('assets/images/hero_collage_1.jpg', 22.0, 4.0, 0.0),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ForgeSpace.lg),
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ExcludeSemantics(
                child: SizedBox(
                  width: 110,
                  height: 84,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final (image, x, y, deg) in _thumbs)
                        Positioned(
                          left: x,
                          top: y,
                          child: Transform.rotate(
                            angle: deg * 3.14159 / 180,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: ForgeColors.forgeCream, width: 3),
                                boxShadow: [BoxShadow(color: ForgeColors.ink.withValues(alpha: 0.18), blurRadius: 6, offset: const Offset(0, 2))],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: Image.asset(image, width: 54, height: 54, fit: BoxFit.cover),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 76,
                        top: -2,
                        child: Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: ForgeColors.clay,
                            shape: BoxShape.circle,
                            border: Border.all(color: ForgeColors.forgeCream, width: 2),
                          ),
                          child: Text('?', style: ForgeType.display(fontSize: 17, height: 1, color: ForgeColors.forgeCream)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Can't pick a style?", style: ForgeType.display(fontSize: 19, height: 1.2, color: ForgeColors.ink)),
                    const SizedBox(height: ForgeSpace.xs),
                    Text(
                      "We'll spin through the styles and pick one for you.",
                      style: ForgeType.ui(fontSize: 13.5, height: 1.4, color: ForgeColors.inkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            key: const Key('home-surprise'),
            onPressed: onTap,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: ForgeColors.clayTint,
              foregroundColor: ForgeColors.clayDeep,
              side: const BorderSide(color: ForgeColors.clay, width: 1.5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ForgeRadius.control)),
              textStyle: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Icons.shuffle_rounded, size: 19),
            label: const Text('Surprise me'),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

/// Styles as small picture chips. Tapping one starts a design with that
/// style already chosen.
class _StyleShelf extends StatelessWidget {
  const _StyleShelf({required this.onPick});
  final ValueChanged<String> onPick;

  static const _styles = [
    ('Japandi', 'assets/images/landing_bg.jpg'),
    ('Bohemian (Boho)', 'assets/images/hero_collage_1.jpg'),
    ('Scandinavian', 'assets/images/hero_collage_2.jpg'),
    ('Modern', 'assets/images/hero_collage_3.jpg'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: HiddenStyles.instance,
      builder: (context, _) {
        final styles = _styles.where((s) => HiddenStyles.instance.isShown(s.$1)).toList();
        return _shelf(styles);
      },
    );
  }

  Widget _shelf(List<(String, String)> styles) {
    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: styles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final (name, image) = styles[i];
          final label = name.replaceAll('Bohemian (Boho)', 'Boho');
          return Semantics(
            button: true,
            label: 'Start a $label design',
            excludeSemantics: true,
            child: Pressable(
              onTap: () => onPick(name),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                decoration: BoxDecoration(
                  color: ForgeColors.paper,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: ForgeColors.line),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.asset(image, width: 44, height: 44, fit: BoxFit.cover),
                    ),
                    const SizedBox(width: 10),
                    Text(label, style: ForgeType.ui(fontSize: 14.5, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
class _SampleCard extends StatelessWidget {
  const _SampleCard({required this.width, required this.image, required this.chips, required this.title, required this.subtitle});
  final double width;
  final Widget image;
  final List<Color> chips;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(ForgeRadius.control - 2), child: image)),
          const SizedBox(height: 6),
          ChipStrip(colors: chips, height: 12),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w700, color: ForgeColors.ink)),
                const SizedBox(height: 2),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// No designs yet: a clay-tint band, the three steps, and a start link.
class _RecentEmpty extends StatelessWidget {
  const _RecentEmpty({required this.onStart});
  final VoidCallback onStart;

  static const _steps = [
    ('Snap your room', 'Take or upload one photo'),
    ('Pick a style', 'Choose a look, or let us spin one'),
    ('Get your design', 'Render, palette and shopping list'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: ForgeColors.paper,
        borderRadius: BorderRadius.circular(ForgeRadius.card),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: ForgeColors.clayTint,
            padding: const EdgeInsets.all(ForgeSpace.lg),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: ForgeColors.paper, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.image_outlined, size: 21, color: ForgeColors.clayDeep),
                ),
                const SizedBox(width: ForgeSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No designs yet', style: ForgeType.display(fontSize: 19, height: 1.2, color: ForgeColors.ink)),
                      const SizedBox(height: 3),
                      Text('Your designs will show up here.', style: ForgeType.ui(fontSize: 13.5, height: 1.4, color: ForgeColors.clayDeep)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(ForgeSpace.lg, ForgeSpace.lg, ForgeSpace.lg, ForgeSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < _steps.length; i++) ...[
                  if (i > 0) const _StepDots(),
                  _Step(number: i + 1, title: _steps[i].$1, subtitle: _steps[i].$2, last: i == _steps.length - 1),
                ],
                const SizedBox(height: ForgeSpace.sm),
                TextButton(
                  key: const Key('recent-empty-start'),
                  onPressed: onStart,
                  style: TextButton.styleFrom(
                    foregroundColor: ForgeColors.clay,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 44),
                    textStyle: ForgeType.ui(fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [Flexible(child: Text('Start your first design')), SizedBox(width: 6), Icon(Icons.arrow_forward_rounded, size: 17)],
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

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.subtitle, required this.last});
  final int number;
  final String title;
  final String subtitle;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: last ? ForgeColors.clay : ForgeColors.clayTint,
              border: last ? null : Border.all(color: const Color(0xFFE5C7B3), width: 1.5),
            ),
            child: Text('$number', style: ForgeType.numeral(fontSize: 21, color: last ? ForgeColors.forgeCream : ForgeColors.clay)),
          ),
          const SizedBox(width: ForgeSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                const SizedBox(height: 2),
                Text(subtitle, style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The dotted line joining one step's circle to the next.
class _StepDots extends StatelessWidget {
  const _StepDots();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 21),
      child: SizedBox(
        height: 12,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(
            3,
            (_) => Container(width: 2, height: 2, decoration: const BoxDecoration(color: Color(0xFFC9B8A2), shape: BoxShape.circle)),
          ),
        ),
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.report});
  final DesignReport report;

  @override
  Widget build(BuildContext context) {
    final chips = report.colorPalette.take(5).map((c) => c.color).toList();
    final meta = [report.roomType, report.style].where((s) => s.isNotEmpty).join(' · ');
    return Semantics(
      button: true,
      label: 'Open ${report.title}',
      excludeSemantics: true,
      child: Pressable(
        onTap: () {
          context.read<DesignFlowProvider>().viewReport(report);
          Navigator.push(context, ForgeAnimations.fadeThrough(const ReportScreen()));
        },
        child: _SampleCard(
          width: 200,
          image: DesignThumb(report: report),
          chips: chips,
          title: report.title,
          subtitle: meta.isEmpty ? 'Custom' : meta,
        ),
      ),
    );
  }
}
