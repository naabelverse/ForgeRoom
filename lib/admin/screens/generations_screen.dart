import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

const _filters = [('', 'All'), ('failed', 'Failed'), ('counted', 'Counted'), ('rerender', 'Re-renders')];

/// Result chip for a `describeGeneration` result (backend/utils/admin.js).
Widget generationResultChip(Object? result) => switch (result) {
      'counted' => const StateChip('Counted', ChipTone.ok),
      'given_back' => const StateChip('Given back', ChipTone.critical),
      'running' => const StateChip('Running', ChipTone.neutral),
      'stopped_counted' => const StateChip('Stopped, counted', ChipTone.warning),
      _ => const StateChip('Stopped', ChipTone.neutral),
    };

/// One step cell: ✓ ok, ✕ failed, … still running, – not reached; a count when called more than once.
class GenerationStep extends StatelessWidget {
  const GenerationStep(this.name, this.step, {super.key});
  final String name;
  final Object? step;

  @override
  Widget build(BuildContext context) {
    final s = step is Map ? step as Map : const {};
    final n = (s['n'] as num?)?.toInt() ?? 0;
    final (mark, color, said) = switch (s['state']) {
      'ok' => ('✓', ForgeColors.olive, 'done'),
      'fail' => ('✕', ForgeColors.danger, 'failed'),
      'wait' => ('…', ForgeColors.inkSoft, 'running'),
      _ => ('–', ForgeColors.inkSoft, 'not reached'),
    };
    return Semantics(
      label: '$name: $said${n > 1 ? ', $n calls' : ''}',
      excludeSemantics: true,
      child:
          Text(n > 1 ? '$mark $n' : mark, style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

/// Generations: every design attempt (one ticket each), newest first, with how
/// far each step got. A failed photo check, plan or render gives the design back.
class GenerationsScreen extends StatefulWidget {
  const GenerationsScreen({super.key});

  @override
  State<GenerationsScreen> createState() => _GenerationsScreenState();
}

class _GenerationsScreenState extends State<GenerationsScreen> with PagedList<GenerationsScreen> {
  String _show = '';

  @override
  String get listPath => '/api/admin/generations';

  @override
  Map<String, String> get listQuery => {'show': _show};

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Widget build(BuildContext context) {
    AdminColumn<Json> step(String label, String key) =>
        AdminColumn(label, width: 92, (g) => GenerationStep(label, (g['steps'] as Map?)?[key]));
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Monitor', title: 'Generations'),
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(
          'Each design attempt and how far each step got: ✓ done, ✕ failed, – not reached. '
          'A failed photo check, plan or render gives the design back to the user.',
          style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.inkSoft, height: 1.45),
        ),
      ),
      FilterBar(children: [
        for (final (value, label) in _filters)
          ChoiceChip(
            label: Text(label),
            selected: _show == value,
            showCheckmark: false,
            selectedColor: ForgeColors.ink,
            backgroundColor: ForgeColors.paper,
            side: BorderSide(color: _show == value ? ForgeColors.ink : ForgeColors.line),
            labelStyle: ForgeType.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _show == value ? ForgeColors.forgeCream : ForgeColors.ink),
            onSelected: (_) {
              setState(() => _show = value);
              reload();
            },
          ),
      ]),
      listOr(AdminTable<Json>(
        rows: items,
        idOf: (g) => '${g['_id']}',
        page: page,
        total: total,
        limit: limit,
        onPage: (p) => reload(toPage: p),
        emptyText: 'No design attempts match this filter.',
        columns: [
          AdminColumn('When', width: 132, (g) => Text(fmtDate(g['createdAt'], pattern: 'd MMM, h:mm a'))),
          AdminColumn('User', flex: 2, (g) {
            final who = ownerName(g['userId']);
            return Text(g['kind'] == 'rerender' ? '$who · re-render' : who,
                maxLines: 1, overflow: TextOverflow.ellipsis);
          }),
          AdminColumn(
              'Account',
              width: 84,
              (g) => Text(switch (g['plan']) {
                    'pro' => 'Pro',
                    'admin' => 'Admin',
                    _ => 'Free',
                  })),
          step('Photo', 'photo'),
          step('Plan', 'plan'),
          step('Furniture', 'furniture'),
          step('Render', 'render'),
          AdminColumn('Result', width: 150, (g) => generationResultChip(g['result'])),
        ],
      )),
    ]);
  }
}
