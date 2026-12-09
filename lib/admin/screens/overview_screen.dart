import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/design_rating.dart';
import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/charts.dart';
import '../widgets/funnel_card.dart';
import '../widgets/report_dialog.dart';

/// Where an attention item's action button goes.
AdminSection sectionForAction(String action) => switch (action) {
      'View feedback' => AdminSection.feedback,
      'View message' => AdminSection.support,
      'View system status' => AdminSection.system,
      'Open Settings' => AdminSection.settings,
      _ => AdminSection.usage,
    };

/// Dashboard: KPIs, charts, Needs attention, latest designs, API budget.
class OverviewScreen extends StatefulWidget {
  const OverviewScreen(
      {super.key,
      required this.onNavigate,
      this.now,
      this.onAttention,
      this.onOpenDesignRatings,
      this.onNewAnnouncement});

  final ValueChanged<AdminSection> onNavigate;

  /// "View all" on the Design ratings card: Feedback opened on that tab.
  final VoidCallback? onOpenDesignRatings;
  final VoidCallback? onNewAnnouncement;

  /// The loaded Needs attention items, for the sidebar badges.
  final ValueChanged<List<Map<String, dynamic>>>? onAttention;

  /// Injected in tests; the clock otherwise.
  final DateTime? now;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  int _days = 30;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;
  String _tab = 'all';
  final _dismissed = <String>{};

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<AdminApi>().get('/api/admin/stats', {'days': '$_days'});
      if (!mounted) return;
      setState(() => _data = data);
      widget.onAttention?.call((data['attention'] as List? ?? const []).cast<Map<String, dynamic>>());
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _dismiss(String id) async {
    setState(() => _dismissed.add(id));
    try {
      await context.read<AdminApi>().patch('/api/admin/feedback/$id', {'reviewed': true});
    } on AdminApiException catch (e) {
      if (!mounted) return;
      setState(() => _dismissed.remove(id));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return AdminPage(children: [
      AdminPageHeader(
        eyebrow: DateFormat('EEEE, d MMMM').format(_now),
        title: 'Overview',
        actions: [
          _DaysToggle(
            value: _days,
            onChanged: (d) {
              setState(() => _days = d);
              _load();
            },
          ),
          PillButton(
            label: 'Monthly report',
            style: PillStyle.outline,
            onPressed: () => showReportDialog(context, now: widget.now),
          ),
          PillButton(
            label: 'New announcement',
            icon: Icons.add,
            onPressed: widget.onNewAnnouncement ?? () => widget.onNavigate(AdminSection.announcements),
          ),
        ],
      ),
      if (_error != null) ...[ErrorPanel(message: _error!, onRetry: _load), const SizedBox(height: 20)],
      if (data == null && _loading) const LoadingPanel(),
      if (data != null) ..._content(data),
    ]);
  }

  List<Widget> _content(Map<String, dynamic> d) {
    final attention = [
      for (final a in (d['attention'] as List? ?? const []).cast<Map<String, dynamic>>())
        if (!_dismissed.contains(a['targetId'])) a,
    ];
    final banner = attention.where((a) => a['kind'] == 'system' && a['level'] != 'info').firstOrNull;
    return [
      if (banner != null) ...[
        _AlertBanner(item: banner, onAction: () => widget.onNavigate(sectionForAction('${banner['action']}'))),
        const SizedBox(height: 20),
      ],
      _KpiStrip(
          kpis: (d['kpis'] as Map?)?.cast<String, dynamic>() ?? const {}, series: d['series'] as Map? ?? const {}),
      const SizedBox(height: 24),
      _TwoUp(left: _designsCard(d), right: _ratingsCard(d)),
      const SizedBox(height: 20),
      _TwoUp(left: _attentionCard(attention), right: _designRatingsCard(d)),
      const SizedBox(height: 20),
      _TwoUp(
        left: _latestCard(d),
        right: _BudgetCard(budget: (d['budget'] as Map?)?.cast<String, dynamic>() ?? const {}, now: _now),
      ),
      const SizedBox(height: 20),
      _TwoUp(
        flexLeft: 6,
        flexRight: 6,
        left: AdminCard(title: 'Top styles', child: _topList(d['topStyles'])),
        right: AdminCard(title: 'Top room types', child: _topList(d['topRoomTypes'])),
      ),
      const SizedBox(height: 20),
      FunnelCard(now: _now),
    ];
  }

  Widget _topList(Object? rows) {
    final items = [
      for (final r in (rows as List? ?? const []).cast<Map<String, dynamic>>())
        ('${r['name']}', (r['count'] as num?) ?? 0),
    ];
    return items.isEmpty ? const EmptyPanel('No designs yet.') : BarList(items);
  }

  Widget _designsCard(Map<String, dynamic> d) {
    final days = ((d['series'] as Map?)?['designs'] as List? ?? const []).cast<Map<String, dynamic>>();
    return AdminCard(
      title: 'Designs per day',
      trailing: Wrap(spacing: 14, children: [
        _legend(ForgeColors.clay, 'Rendered'),
        _legend(ForgeColors.clayTint, 'Text only'),
      ]),
      child: StackedBarChart(
        [for (final day in days) (((day['rendered'] as num?) ?? 0).toInt(), ((day['textOnly'] as num?) ?? 0).toInt())],
        labels: [for (final day in days) '${day['date']}'],
      ),
    );
  }

  Widget _legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
      ]);

  Widget _designRatingsCard(Map<String, dynamic> d) {
    final r = (d['designRatings'] as Map?) ?? const {};
    final up = ((r['up'] as num?) ?? 0).toInt();
    final down = ((r['down'] as num?) ?? 0).toInt();
    final reasons = (r['reasons'] as Map?) ?? const {};
    return AdminCard(
      title: 'Design ratings',
      child: up + down == 0
          ? const EmptyPanel('No design ratings yet.')
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${(100 * up / (up + down)).round()}%',
                    style: ForgeType.display(fontSize: 34, color: ForgeColors.ink)),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('liked · from ${plural((up + down).toInt(), 'rating')}',
                      style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
                ),
              ]),
              const SizedBox(height: 8),
              BarList([for (final e in ratingReasons.entries) (e.value, (reasons[e.key] as num?) ?? 0)],
                  labelWidth: 200),
              const SizedBox(height: 12),
              PillButton(
                  label: 'View all',
                  style: PillStyle.outline,
                  onPressed: widget.onOpenDesignRatings ?? () => widget.onNavigate(AdminSection.feedback)),
            ]),
    );
  }

  Widget _ratingsCard(Map<String, dynamic> d) {
    final ratings = (d['ratings'] as List? ?? const [0, 0, 0, 0, 0]).cast<num>();
    final kpis = (d['kpis'] as Map?) ?? const {};
    final comments = (d['comments'] as List? ?? const []).cast<Map<String, dynamic>>();
    return AdminCard(
      title: 'What people say',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${kpis['avgRating'] ?? 0}', style: ForgeType.display(fontSize: 34, color: ForgeColors.ink)),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('from ${plural((kpis['ratingCount'] as num? ?? 0).toInt(), 'rating')}',
                    style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          BarList([for (var s = 5; s >= 1; s--) ('$s ★', ratings.length >= s ? ratings[s - 1] : 0)], labelWidth: 40),
          for (final c in comments) ...[
            const Divider(height: 24, color: ForgeColors.line),
            Text('“${c['comment']}”', style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.ink, height: 1.4)),
            const SizedBox(height: 4),
            Text('${ownerName(c['userId'])} · ${c['rating']}★ · ${fmtDate(c['createdAt'], pattern: 'd MMM')}',
                style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
          ],
        ],
      ),
    );
  }

  Widget _attentionCard(List<Map<String, dynamic>> all) {
    final shown = _tab == 'all' ? all : all.where((a) => a['kind'] == _tab).toList();
    int count(String kind) => kind == 'all' ? all.length : all.where((a) => a['kind'] == kind).length;
    return AdminCard(
      title: 'Needs attention',
      trailing: Wrap(spacing: 6, children: [
        for (final (key, label) in const [
          ('all', 'All'),
          ('feedback', 'Feedback'),
          ('support', 'Support'),
          ('system', 'System')
        ])
          _TabChip(
            key: Key('attention-tab-$key'),
            label: '$label ${count(key)}',
            selected: _tab == key,
            onTap: () => setState(() => _tab = key),
          ),
      ]),
      child: shown.isEmpty
          ? const EmptyPanel('Nothing needs attention right now.')
          : Column(children: [
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: ForgeColors.line),
                _AttentionRow(
                  item: shown[i],
                  onDismiss: shown[i]['kind'] == 'feedback' && shown[i]['targetId'] != null
                      ? () => _dismiss('${shown[i]['targetId']}')
                      : null,
                  onAction: () => widget.onNavigate(sectionForAction('${shown[i]['action']}')),
                ),
              ],
            ]),
    );
  }

  Widget _latestCard(Map<String, dynamic> d) {
    final rows = (d['latestDesigns'] as List? ?? const []).cast<Map<String, dynamic>>();
    final head = ForgeType.ui(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1, color: ForgeColors.inkSoft);
    return AdminCard(
      title: 'Latest designs',
      trailing: TextButton(
        onPressed: () => widget.onNavigate(AdminSection.designs),
        style: TextButton.styleFrom(foregroundColor: ForgeColors.clay, minimumSize: const Size(44, 44)),
        child: const Text('View all'),
      ),
      child: rows.isEmpty
          ? const EmptyPanel('No designs yet.')
          : Column(children: [
              Row(children: [
                SizedBox(width: 100, child: Text('PALETTE', style: head)),
                Expanded(flex: 3, child: Text('DESIGN', style: head)),
                const SizedBox(width: 16),
                Expanded(flex: 2, child: Text('USER', style: head)),
                const SizedBox(width: 16),
                SizedBox(width: 92, child: Text('RENDER', style: head)),
                SizedBox(width: 72, child: Text('WHEN', style: head)),
              ]),
              const SizedBox(height: 8),
              for (final r in rows) ...[
                const Divider(height: 1, color: ForgeColors.line),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    SizedBox(
                      width: 100,
                      child:
                          Align(alignment: Alignment.centerLeft, child: PaletteStrip(paletteColors(r['colorPalette']))),
                    ),
                    Expanded(
                      flex: 3,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${r['title'] ?? 'Untitled'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ForgeType.ui(fontSize: 13.5, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                        Text([r['roomType'], r['style']].whereType<String>().join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
                      ]),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: Text(ownerName(r['userId']),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink)),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 92,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: '${r['generatedImageUrl'] ?? ''}'.isEmpty
                            ? const StateChip('Text only', ChipTone.neutral)
                            : const StateChip('Rendered', ChipTone.ok),
                      ),
                    ),
                    SizedBox(
                      width: 72,
                      child: Text(timeAgo(r['createdAt'], _now),
                          style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
                    ),
                  ]),
                ),
              ],
            ]),
    );
  }
}

/// Two cards side by side (8/12 + 4/12 by default), stacked when narrow.
class _TwoUp extends StatelessWidget {
  const _TwoUp({required this.left, required this.right, this.flexLeft = 8, this.flexRight = 4});
  final Widget left;
  final Widget right;
  final int flexLeft;
  final int flexRight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 1000) {
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 20), right]);
      }
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: flexLeft, child: left),
          const SizedBox(width: 20),
          Expanded(flex: flexRight, child: right),
        ]),
      );
    });
  }
}

class _DaysToggle extends StatefulWidget {
  const _DaysToggle({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_DaysToggle> createState() => _DaysToggleState();
}

class _DaysToggleState extends State<_DaysToggle> {
  int? _focused;

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: ForgeColors.chalk,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ForgeColors.line),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final d in const [7, 30, 90])
          Semantics(
            button: true,
            selected: d == value,
            // Tab-focusable, Enter/Space picks; focus shows as a clay border, no grey fill.
            child: InkWell(
              onTap: () => widget.onChanged(d),
              onFocusChange: (f) => setState(() => _focused = f ? d : (_focused == d ? null : _focused)),
              borderRadius: BorderRadius.circular(999),
              splashFactory: NoSplash.splashFactory,
              focusColor: Colors.transparent,
              hoverColor: Colors.transparent,
              highlightColor: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: d == value ? ForgeColors.paper : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _focused == d ? ForgeColors.clay : Colors.transparent),
                ),
                child: Text('$d days',
                    style: ForgeType.ui(
                      fontSize: 13,
                      fontWeight: d == value ? FontWeight.w600 : FontWeight.w500,
                      color: d == value ? ForgeColors.ink : ForgeColors.inkSoft,
                    )),
              ),
            ),
          ),
      ]),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      splashFactory: NoSplash.splashFactory,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? ForgeColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? ForgeColors.ink : ForgeColors.line),
        ),
        child: Text(label,
            style: ForgeType.ui(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? ForgeColors.forgeCream : ForgeColors.ink,
              fontFeatures: ForgeType.tabular,
            )),
      ),
    );
  }
}

(String, ChipTone) _levelChip(Object? level) => switch (level) {
      'critical' => ('Critical', ChipTone.critical),
      'warning' => ('Warning', ChipTone.warning),
      _ => ('Info', ChipTone.neutral),
    };

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.item, required this.onAction});
  final Map<String, dynamic> item;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final critical = item['level'] == 'critical';
    final fg = critical ? AdminTones.criticalFg : AdminTones.warningFg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: critical ? AdminTones.criticalBg : AdminTones.warningBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(children: [
        Icon(Icons.warning_amber_rounded, color: fg, size: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '${item['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: '  ${item['body']}'),
            ]),
            style: ForgeType.ui(fontSize: 13.5, color: fg),
          ),
        ),
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(foregroundColor: fg, minimumSize: const Size(44, 44)),
          child: Text('${item['action']}'),
        ),
      ]),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({required this.item, required this.onAction, this.onDismiss});
  final Map<String, dynamic> item;
  final VoidCallback onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = _levelChip(item['level']);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 84, child: Align(alignment: Alignment.topLeft, child: StateChip(label, tone))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${item['title']}',
                style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
            const SizedBox(height: 2),
            Text('${item['body']}', style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink, height: 1.4)),
            const SizedBox(height: 4),
            Text('${item['meta'] ?? ''}', style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
          ]),
        ),
        const SizedBox(width: 12),
        if (onDismiss != null)
          TextButton(
            key: Key('attention-dismiss-${item['targetId']}'),
            onPressed: onDismiss,
            style: TextButton.styleFrom(foregroundColor: ForgeColors.inkSoft, minimumSize: const Size(44, 44)),
            child: const Text('Dismiss'),
          ),
        PillButton(label: '${item['action']}', style: PillStyle.outline, onPressed: onAction),
      ]),
    );
  }
}

class _KpiStrip extends StatelessWidget {
  const _KpiStrip({required this.kpis, required this.series});
  final Map<String, dynamic> kpis;
  final Map series;

  @override
  Widget build(BuildContext context) {
    List<num> col(String name, num Function(Map) f) =>
        [for (final r in (series[name] as List? ?? const [])) f(r as Map)];
    final signups = col('users', (r) => (r['count'] as num?) ?? 0);
    final designs = col('designs', (r) => ((r['rendered'] as num?) ?? 0) + ((r['textOnly'] as num?) ?? 0));
    final totalUsers = (kpis['users'] as num?) ?? 0;
    // Users over the window: today's total minus the sign-ups still to come.
    var running = totalUsers - signups.fold<num>(0, (a, b) => a + b);
    final cumulative = [for (final s in signups) running += s];
    final cells = [
      _Kpi('Users', '$totalUsers', 'all time', cumulative),
      _Kpi('New this week', '${kpis['newUsers'] ?? 0}', 'sign-ups', signups, delta: kpis['newUsers'] as num?),
      _Kpi('Designs', '${kpis['designs'] ?? 0}', '+${kpis['newDesigns'] ?? 0} this week', designs,
          delta: kpis['newDesigns'] as num?),
      _Kpi('Avg rating', '${kpis['avgRating'] ?? 0}', plural((kpis['ratingCount'] as num? ?? 0).toInt(), 'rating'), const []),
      _Kpi('Pro users', '${kpis['proUsers'] ?? 0}', 'subscribed', const []),
      _Kpi('Announcements', '${kpis['activeAnnouncements'] ?? 0}', 'active', const []),
    ];
    return LayoutBuilder(builder: (context, box) {
      final perRow = box.maxWidth >= 1000 ? 6 : (box.maxWidth >= 600 ? 3 : 2);
      return Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: ForgeColors.ink, width: 2))),
        child: Wrap(children: [
          for (var i = 0; i < cells.length; i++)
            SizedBox(
              width: box.maxWidth / perRow,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                decoration: BoxDecoration(
                  border: Border(
                    left: i % perRow == 0 ? BorderSide.none : const BorderSide(color: ForgeColors.line),
                    bottom: const BorderSide(color: ForgeColors.line),
                  ),
                ),
                child: cells[i],
              ),
            ),
        ]),
      );
    });
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.label, this.value, this.sub, this.spark, {this.delta});
  final String label;
  final String value;
  final String sub;
  final List<num> spark;
  final num? delta;

  @override
  Widget build(BuildContext context) {
    final up = (delta ?? 0) > 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      eyebrowText(label),
      const SizedBox(height: 6),
      Text(value, style: ForgeType.display(fontSize: 30, color: ForgeColors.ink, height: 1.1)),
      const SizedBox(height: 4),
      Text(sub,
          style: ForgeType.ui(
            fontSize: 12,
            fontWeight: up ? FontWeight.w600 : FontWeight.w400,
            color: up ? ForgeColors.olive : ForgeColors.inkSoft,
          )),
      const SizedBox(height: 8),
      spark.length < 2 ? const SizedBox(height: 28) : Sparkline(spark, color: ForgeColors.clay),
    ]);
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.budget, required this.now});
  final Map<String, dynamic> budget;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final used = (budget['ikeaUsed'] as num?) ?? 0;
    final quota = (budget['ikeaQuota'] as num?) ?? 250;
    final expires = DateTime.tryParse('${budget['keyExpires']}');
    final daysLeft = expires?.difference(DateTime(now.year, now.month, now.day)).inDays;
    final month = DateTime.tryParse('${budget['month']}-01');
    final muted = ForgeType.ui(fontSize: 12.5, color: ForgeColors.forgeCream.withValues(alpha: 0.7));
    final strong = ForgeType.ui(
        fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.forgeCream, fontFeatures: ForgeType.tabular);
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [Expanded(child: Text(label, style: muted)), Text(value, style: strong)]),
        );
    final share = quota == 0 ? 0.0 : (used / quota).clamp(0, 1).toDouble();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: ForgeColors.ink, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('API budget', style: ForgeType.display(fontSize: 20, color: ForgeColors.forgeCream)),
        Text(month == null ? 'This month' : DateFormat('MMMM yyyy').format(month), style: muted),
        const SizedBox(height: 14),
        row('Claude calls', '${budget['claudeCalls'] ?? 0}'),
        row('Room renders', '${budget['renders'] ?? 0}'),
        row('IKEA searches', '$used / $quota'),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 6,
              backgroundColor: ForgeColors.forgeCream.withValues(alpha: 0.15),
              color: share >= 0.8 ? const Color(0xFFF2D9A6) : ForgeColors.clayTint,
            ),
          ),
        ),
        row('Estimated cost', NumberFormat.currency(symbol: r'$').format((budget['cost'] as num?) ?? 0)),
        const Divider(height: 24, color: Color(0x33FFF8F0)),
        if (expires != null)
          Text(
            daysLeft! < 0
                ? 'Anthropic key expired on ${DateFormat('d MMM yyyy').format(expires)}'
                : 'Anthropic key expires ${DateFormat('d MMM yyyy').format(expires)} · $daysLeft days',
            style: muted,
          ),
      ]),
    );
  }
}
