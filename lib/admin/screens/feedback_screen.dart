import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';
import '../widgets/charts.dart';
import 'design_ratings_view.dart';

String stars(Object? rating) {
  final n = ((rating as num?) ?? 0).toInt().clamp(0, 5);
  return '${'★' * n}${'☆' * (5 - n)}';
}

/// Feedback: rating distribution, star and reviewed filters, and a detail
/// panel to mark an entry reviewed.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key, this.designTab = false});

  /// Opens on the Design ratings tab instead of App ratings.
  final bool designTab;

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> with PagedList<FeedbackScreen> {
  String _rating = '';
  String _reviewed = '';
  Json? _selected;
  bool _busy = false;
  bool _designTab = false;

  @override
  String get listPath => '/api/admin/feedback';

  @override
  Map<String, String> get listQuery => {'rating': _rating, 'reviewed': _reviewed};

  @override
  void initState() {
    super.initState();
    _designTab = widget.designTab;
    reload();
  }

  Future<void> _setReviewed(bool reviewed) async {
    final id = _selected!['_id'];
    setState(() => _busy = true);
    try {
      final res = await api.patch('/api/admin/feedback/$id', {'reviewed': reviewed});
      // Only reviewedAt: the response's userId isn't populated.
      final change = {'_id': id, 'reviewedAt': (res['feedback'] as Map?)?['reviewedAt']};
      replaceItem(change);
      if (mounted) setState(() => _selected = {..._selected!, ...change});
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = (listBody['stats'] as Map?) ?? const {};
    final dist = (stats['distribution'] as List? ?? const [0, 0, 0, 0, 0]).cast<num>();
    return AdminPage(children: [
      // The CSV export covers app ratings only.
      AdminPageHeader(
          eyebrow: 'Manage', title: 'Feedback', actions: [if (!_designTab) const ExportButton('feedback')]),
      FilterBar(children: [
        for (final (isDesign, label) in const [(false, 'App ratings'), (true, 'Design ratings')])
          ChoiceChip(
            label: Text(label),
            selected: _designTab == isDesign,
            showCheckmark: false,
            selectedColor: ForgeColors.ink,
            backgroundColor: ForgeColors.paper,
            side: BorderSide(color: _designTab == isDesign ? ForgeColors.ink : ForgeColors.line),
            labelStyle: ForgeType.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _designTab == isDesign ? ForgeColors.forgeCream : ForgeColors.ink),
            onSelected: (_) => setState(() => _designTab = isDesign),
          ),
      ]),
      if (_designTab)
        const DesignRatingsView()
      else
        ..._appRatings(stats, dist),
    ]);
  }

  List<Widget> _appRatings(Map stats, List<num> dist) {
    return [
      AdminCard(
        child: LayoutBuilder(builder: (context, box) {
          final summary = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            eyebrowText('Average rating'),
            const SizedBox(height: 4),
            Text('${stats['average'] ?? 0}', style: ForgeType.display(fontSize: 40, color: ForgeColors.ink)),
            Text('from ${plural((stats['count'] as num? ?? 0).toInt(), 'rating')}', style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
          ]);
          final bars =
              BarList([for (var s = 5; s >= 1; s--) ('$s ★', dist.length >= s ? dist[s - 1] : 0)], labelWidth: 40);
          return box.maxWidth < 600
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [summary, const SizedBox(height: 12), bars])
              : Row(children: [SizedBox(width: 220, child: summary), Expanded(child: bars)]);
        }),
      ),
      const SizedBox(height: 20),
      FilterBar(children: [
        for (final (value, label) in const [
          ('', 'All'),
          ('5', '5★'),
          ('4', '4★'),
          ('3', '3★'),
          ('2', '2★'),
          ('1', '1★')
        ])
          ChoiceChip(
            label: Text(label),
            selected: _rating == value,
            showCheckmark: false,
            selectedColor: ForgeColors.ink,
            backgroundColor: ForgeColors.paper,
            side: BorderSide(color: _rating == value ? ForgeColors.ink : ForgeColors.line),
            labelStyle: ForgeType.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _rating == value ? ForgeColors.forgeCream : ForgeColors.ink),
            onSelected: (_) {
              setState(() => _rating = value);
              reload();
            },
          ),
        FilterDropdown(
          value: _reviewed,
          options: const [('', 'Reviewed or not'), ('false', 'Not reviewed'), ('true', 'Reviewed')],
          onChanged: (v) {
            setState(() => _reviewed = v);
            reload();
          },
        ),
      ]),
      TableDetailLayout(
        table: listOr(AdminTable<Json>(
          rows: items,
          idOf: (f) => '${f['_id']}',
          page: page,
          total: total,
          limit: limit,
          onPage: (p) => reload(toPage: p),
          selected: _selected?['_id']?.toString(),
          onSelect: (f) => setState(() => _selected = f),
          emptyText: 'No feedback matches these filters.',
          columns: [
            AdminColumn(
                'Rating', width: 92, (f) => Text(stars(f['rating']), style: const TextStyle(color: ForgeColors.clay))),
            AdminColumn('Comment', flex: 5, (f) {
              final text = '${f['comment'] ?? ''}';
              return Text(text.isEmpty ? 'No comment' : text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.isEmpty ? ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft) : null);
            }),
            AdminColumn(
                'User', flex: 2, (f) => Text(ownerName(f['userId']), maxLines: 1, overflow: TextOverflow.ellipsis)),
            AdminColumn('Date', width: 104, (f) => Text(fmtDate(f['createdAt']))),
            AdminColumn('Status', width: 104, (f) {
              return f['reviewedAt'] == null
                  ? const StateChip('New', ChipTone.warning)
                  : const StateChip('Reviewed', ChipTone.neutral);
            }),
          ],
        )),
        detail: _selected == null ? null : _detailPanel(_selected!),
        placeholder: 'Select feedback to read it in full.',
      ),
    ];
  }

  Widget _detailPanel(Json f) {
    final owner = f['userId'];
    final reviewed = f['reviewedAt'] != null;
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(stars(f['rating']), style: ForgeType.ui(fontSize: 20, color: ForgeColors.clay)),
        const SizedBox(height: 10),
        SelectableText(
          '${f['comment'] ?? ''}'.isEmpty ? 'No comment left.' : '${f['comment']}',
          semanticsLabel: '${f['comment'] ?? ''}'.isEmpty ? 'No comment left.' : '${f['comment']}',
          style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.ink, height: 1.5),
        ),
        const SizedBox(height: 16),
        DetailLine('From', owner is Map ? '${owner['name'] ?? ''} · ${owner['email'] ?? ''}' : ''),
        DetailLine('Sent', fmtDate(f['createdAt'], pattern: 'd MMM yyyy, h:mm a')),
        DetailLine('Reviewed', reviewed ? fmtDate(f['reviewedAt']) : 'Not yet'),
        Align(
          alignment: Alignment.centerLeft,
          child: PillButton(
            label: reviewed ? 'Mark as not reviewed' : 'Mark reviewed',
            style: reviewed ? PillStyle.outline : PillStyle.primary,
            busy: _busy,
            onPressed: () => _setReviewed(!reviewed),
          ),
        ),
      ]),
    );
  }
}
