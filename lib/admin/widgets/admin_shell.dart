import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_session.dart';
import 'admin_widgets.dart';
import 'brand_mark.dart';

enum AdminSection {
  overview,
  appActivity,
  usage,
  ikeaCache,
  generations,
  payments,
  system,
  users,
  designs,
  styles,
  announcements,
  feedback,
  support,
  settings,
  activity,
  admins,
}

extension AdminSectionInfo on AdminSection {
  String get label => switch (this) {
        AdminSection.overview => 'Overview',
        AdminSection.appActivity => 'App activity',
        AdminSection.usage => 'API usage',
        AdminSection.ikeaCache => 'IKEA cache',
        AdminSection.generations => 'Generations',
        AdminSection.payments => 'Payments',
        AdminSection.system => 'System status',
        AdminSection.users => 'Users',
        AdminSection.designs => 'Designs',
        AdminSection.styles => 'Styles',
        AdminSection.announcements => 'Announcements',
        AdminSection.feedback => 'Feedback',
        AdminSection.support => 'Support',
        AdminSection.settings => 'Settings',
        AdminSection.activity => 'Activity log',
        AdminSection.admins => 'Admins',
      };

  IconData get icon => switch (this) {
        AdminSection.overview => Icons.space_dashboard_outlined,
        AdminSection.appActivity => Icons.insights_outlined,
        AdminSection.usage => Icons.bolt_outlined,
        AdminSection.ikeaCache => Icons.inventory_2_outlined,
        AdminSection.generations => Icons.auto_awesome_outlined,
        AdminSection.payments => Icons.payments_outlined,
        AdminSection.system => Icons.monitor_heart_outlined,
        AdminSection.users => Icons.people_outline,
        AdminSection.designs => Icons.chair_outlined,
        AdminSection.styles => Icons.palette_outlined,
        AdminSection.announcements => Icons.campaign_outlined,
        AdminSection.feedback => Icons.star_outline,
        AdminSection.support => Icons.mail_outline,
        AdminSection.settings => Icons.tune,
        AdminSection.activity => Icons.history,
        AdminSection.admins => Icons.admin_panel_settings_outlined,
      };
}

const _groups = [
  (
    'MONITOR',
    [
      AdminSection.overview,
      AdminSection.appActivity,
      AdminSection.usage,
      AdminSection.ikeaCache,
      AdminSection.generations,
      AdminSection.payments,
      AdminSection.system
    ]
  ),
  (
    'MANAGE',
    [
      AdminSection.users,
      AdminSection.designs,
      AdminSection.styles,
      AdminSection.announcements,
      AdminSection.feedback,
      AdminSection.support,
      AdminSection.settings
    ]
  ),
  ('SECURITY', [AdminSection.activity, AdminSection.admins]),
];

/// Sidebar + page. The sidebar becomes a drawer below 900 px.
class AdminShell extends StatelessWidget {
  const AdminShell({
    super.key,
    required this.section,
    required this.onSelect,
    required this.child,
    this.badges = const {},
  });

  final AdminSection section;
  final ValueChanged<AdminSection> onSelect;
  final Widget child;

  /// Count badges per section, e.g. {feedback: '3', usage: '!'}.
  final Map<AdminSection, String> badges;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 900) {
        return Scaffold(
          backgroundColor: ForgeColors.paper,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: 232, child: _Sidebar(section: section, onSelect: onSelect, badges: badges)),
              Expanded(child: child),
            ],
          ),
        );
      }
      return Scaffold(
        backgroundColor: ForgeColors.paper,
        appBar: AppBar(
          backgroundColor: ForgeColors.chalk,
          surfaceTintColor: Colors.transparent,
          title: const BrandMark(),
          shape: const Border(bottom: BorderSide(color: ForgeColors.line)),
        ),
        drawer: Drawer(
          backgroundColor: ForgeColors.chalk,
          shape: const RoundedRectangleBorder(),
          child: Builder(
            builder: (ctx) => _Sidebar(
              section: section,
              badges: badges,
              onSelect: (s) {
                Navigator.of(ctx).pop();
                onSelect(s);
              },
            ),
          ),
        ),
        body: child,
      );
    });
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.section, required this.onSelect, required this.badges});

  final AdminSection section;
  final ValueChanged<AdminSection> onSelect;
  final Map<AdminSection, String> badges;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AdminSession>();
    final user = session.user;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ForgeColors.chalk,
        border: Border(right: BorderSide(color: ForgeColors.line)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(20, 22, 16, 18), child: BrandMark()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final (title, items) in _groups) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 14, 10, 6),
                      child: Text(
                        title,
                        style: ForgeType.ui(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.4,
                          color: ForgeColors.inkSoft,
                        ),
                      ),
                    ),
                    for (final s in items)
                      _NavItem(section: s, selected: s == section, badge: badges[s], onTap: () => onSelect(s)),
                  ],
                ],
              ),
            ),
            const Divider(height: 1, color: ForgeColors.line),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.name ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ForgeType.ui(fontSize: 13, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                        Text(user?.email ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ForgeType.ui(fontSize: 11.5, color: ForgeColors.inkSoft)),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: session.signOut,
                    style: TextButton.styleFrom(
                      foregroundColor: ForgeColors.clay,
                      minimumSize: const Size(44, 44),
                      splashFactory: NoSplash.splashFactory,
                    ),
                    child: const Text('Sign out'),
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

class _NavItem extends StatelessWidget {
  const _NavItem({required this.section, required this.selected, required this.onTap, this.badge});

  final AdminSection section;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final alert = badge == '!';
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? ForgeColors.clayTint : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          splashFactory: NoSplash.splashFactory,
          hoverColor: ForgeColors.ink.withValues(alpha: 0.04),
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(section.icon, size: 18, color: selected ? ForgeColors.clay : ForgeColors.inkSoft),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      section.label,
                      style: ForgeType.ui(
                        fontSize: 14,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? ForgeColors.clayDeep : ForgeColors.ink,
                      ),
                    ),
                  ),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: alert ? AdminTones.warningBg : ForgeColors.clay,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge!,
                        style: ForgeType.ui(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: alert ? AdminTones.warningFg : ForgeColors.forgeCream,
                          fontFeatures: ForgeType.tabular,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small uppercase eyebrow, serif title, controls on the right.
class AdminPageHeader extends StatelessWidget {
  const AdminPageHeader({super.key, required this.eyebrow, required this.title, this.actions = const []});

  final String eyebrow;
  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        runSpacing: 16,
        spacing: 16,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: ForgeType.ui(
                    fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1.4, color: ForgeColors.inkSoft),
              ),
              const SizedBox(height: 6),
              Text(title, style: ForgeType.display(fontSize: 32, color: ForgeColors.ink, height: 1.1)),
            ],
          ),
          if (actions.isNotEmpty)
            Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
        ],
      ),
    );
  }
}

/// The scrolling page body every admin screen sits in.
class AdminPage extends StatelessWidget {
  const AdminPage({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 48),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}
