import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

const _kindLabels = {
  'vlm': 'Photo analysis',
  'llm': 'Design plan',
  'image': 'Room render',
  'ikea': 'IKEA search',
};

/// Calls per kind for a month, success rate, latency, estimated cost, IKEA
/// quota and the most recent calls.
class UsageScreen extends StatefulWidget {
  const UsageScreen({super.key, this.now});

  /// Injected in tests; the clock otherwise.
  final DateTime? now;

  @override
  State<UsageScreen> createState() => _UsageScreenState();
}

class _UsageScreenState extends State<UsageScreen> {
  late DateTime _month;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

  DateTime get _thisMonth {
    final now = widget.now ?? DateTime.now();
    return DateTime(now.year, now.month);
  }

  @override
  void initState() {
    super.initState();
    _month = _thisMonth;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data =
          await context.read<AdminApi>().get('/api/admin/usage', {'month': DateFormat('yyyy-MM').format(_month)});
      if (mounted) setState(() => _data = data);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _shift(int months) {
    setState(() => _month = DateTime(_month.year, _month.month + months));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return AdminPage(children: [
      AdminPageHeader(eyebrow: 'Monitor', title: 'API usage', actions: [
        Container(
          height: 44,
          decoration: BoxDecoration(
            color: ForgeColors.chalk,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: ForgeColors.line),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(tooltip: 'Previous month', onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left)),
            Text(DateFormat('MMMM yyyy').format(_month),
                style: ForgeType.ui(fontSize: 13.5, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
            IconButton(
              tooltip: 'Next month',
              onPressed: _month.isBefore(_thisMonth) ? () => _shift(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
        ),
      ]),
      Text(
        'Estimated from per-call costs. Earlier rows are backfilled estimates. '
        'IKEA quota tracking started on the day logging went live. These counts come from the call log and '
        "aren't reconciled with the design and user counts on the Overview.",
        style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft),
      ),
      const SizedBox(height: 16),
      if (_error != null) ...[ErrorPanel(message: _error!, onRetry: _load), const SizedBox(height: 20)],
      if (d == null && _loading) const LoadingPanel(),
      if (d != null) ..._content(d),
    ]);
  }

  List<Widget> _content(Map<String, dynamic> d) {
    final byKind = (d['byKind'] as Map?) ?? const {};
    final ikea = (d['ikea'] as Map?) ?? const {};
    final tokens = (d['tokens'] as Map?) ?? const {};
    final recent = (d['recent'] as List? ?? const []).cast<Map<String, dynamic>>();
    final used = (ikea['used'] as num?) ?? 0;
    final quota = (ikea['quota'] as num?) ?? 250;
    final share = quota == 0 ? 0.0 : (used / quota).clamp(0, 1).toDouble();
    final okRate = d['okRate'] as num?;
    final avgMs = d['avgMs'] as num?;
    final number = NumberFormat.decimalPattern();
    final tokensIn = (tokens['input'] as num?) ?? 0;
    final tokensOut = (tokens['output'] as num?) ?? 0;
    final backfilled = (d['backfilledCount'] as num?) ?? 0;
    return [
      Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: ForgeColors.ink, width: 2))),
        child: Wrap(children: [
          for (final kind in const ['vlm', 'llm', 'image', 'ikea'])
            _Figure(_kindLabels[kind]!, number.format((byKind[kind] as num?) ?? 0), 'calls'),
          _Figure('Success rate', okRate == null ? '—' : '$okRate%', 'live calls only'),
          _Figure('Avg latency', avgMs == null ? '—' : '${(avgMs / 1000).toStringAsFixed(1)} s', 'live calls only'),
          _Figure('Estimated cost', NumberFormat.currency(symbol: r'$').format((d['cost'] as num?) ?? 0), 'USD'),
          _Figure('Claude tokens', number.format(tokensIn + tokensOut),
              '${number.format(tokensIn)} in · ${number.format(tokensOut)} out'),
        ]),
      ),
      const SizedBox(height: 20),
      AdminCard(
        title: 'IKEA search quota',
        trailing: Text('$used of $quota',
            style: ForgeType.ui(fontSize: 13, fontWeight: FontWeight.w600, fontFeatures: ForgeType.tabular)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: share,
              minHeight: 8,
              backgroundColor: ForgeColors.chalk,
              color: share >= 0.8 ? AdminTones.warningFg : ForgeColors.clay,
            ),
          ),
          const SizedBox(height: 8),
          Text('${ikea['cached'] ?? 0} more searches were served from the cache and used no quota.',
              style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft)),
        ]),
      ),
      const SizedBox(height: 20),
      AdminCard(
        title: 'Recent calls',
        trailing: backfilled > 0
            ? Text('$backfilled estimated (backfilled) this month',
                style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft))
            : null,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: AdminTable<Json>(
          rows: recent,
          idOf: (r) => '${r['_id']}',
          page: 1,
          total: recent.length,
          limit: recent.isEmpty ? 1 : recent.length,
          emptyText: 'No calls this month.',
          columns: [
            AdminColumn('When', width: 150, (r) => Text(fmtDate(r['createdAt'], pattern: 'd MMM, h:mm a'))),
            AdminColumn('Call', flex: 2, (r) => Text(_kindLabels[r['kind']] ?? '${r['kind']}')),
            AdminColumn(
                'User', flex: 2, (r) => Text(ownerName(r['userId']), maxLines: 1, overflow: TextOverflow.ellipsis)),
            const AdminColumn('Result', width: 170, _result),
            AdminColumn(
                'Latency',
                width: 80,
                alignEnd: true,
                (r) => Text(r['ms'] == null || r['backfilled'] == true ? '—' : '${r['ms']} ms')),
          ],
        ),
      ),
    ];
  }
}

Widget _result(Json r) {
  if (r['backfilled'] == true) return const StateChip('Estimated (backfilled)', ChipTone.neutral);
  if (r['cached'] == true) return const StateChip('Cached', ChipTone.neutral);
  return r['ok'] == true
      ? const StateChip('OK', ChipTone.ok)
      : StateChip('Error ${r['status'] ?? ''}'.trim(), ChipTone.critical);
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, this.sub);
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) => Container(
        width: 210,
        padding: const EdgeInsets.fromLTRB(0, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          eyebrowText(label),
          const SizedBox(height: 6),
          Text(value, style: ForgeType.display(fontSize: 28, color: ForgeColors.ink)),
          Text(sub, style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
        ]),
      );
}
