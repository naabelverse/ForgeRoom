import 'package:flutter/material.dart';

import '../../models/design_rating.dart';
import '../../utils/theme.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// The "Design ratings" tab of Feedback: per-design thumbs up/down with reasons.
class DesignRatingsView extends StatefulWidget {
  const DesignRatingsView({super.key});

  @override
  State<DesignRatingsView> createState() => _DesignRatingsViewState();
}

class _DesignRatingsViewState extends State<DesignRatingsView>
    with PagedList<DesignRatingsView> {
  String _value = '';

  @override
  String get listPath => '/api/admin/design-ratings';

  @override
  Map<String, String> get listQuery => {'value': _value};

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Widget build(BuildContext context) {
    final byStyle =
        ((listBody['stats'] as Map?)?['byStyle'] as List? ?? const [])
            .cast<Map>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FilterBar(children: [
        for (final (value, label) in const [
          ('', 'All'),
          ('up', 'Liked'),
          ('down', 'Not quite')
        ])
          ChoiceChip(
            label: Text(label),
            selected: _value == value,
            showCheckmark: false,
            selectedColor: ForgeColors.ink,
            backgroundColor: ForgeColors.paper,
            side: BorderSide(
                color: _value == value ? ForgeColors.ink : ForgeColors.line),
            labelStyle: ForgeType.ui(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color:
                    _value == value ? ForgeColors.forgeCream : ForgeColors.ink),
            onSelected: (_) {
              setState(() => _value = value);
              reload();
            },
          ),
      ]),
      if (byStyle.isNotEmpty) ...[
        eyebrowText('Liked by style'),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final s in byStyle)
            Container(
              width: 150,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: ForgeColors.paper,
                  border: Border.all(color: ForgeColors.line),
                  borderRadius: BorderRadius.circular(12)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${s['style']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(
                        '${(100 * ((s['up'] as num?) ?? 0) / (((s['total'] as num?) ?? 1) == 0 ? 1 : s['total'] as num)).round()}%',
                        style: ForgeType.display(
                            fontSize: 24, color: ForgeColors.ink)),
                  ]),
            ),
        ]),
        const SizedBox(height: 20),
      ],
      listOr(AdminTable<Json>(
        rows: items,
        idOf: (d) => '${d['_id']}',
        page: page,
        total: total,
        limit: limit,
        onPage: (p) => reload(toPage: p),
        emptyText: 'No design ratings match these filters.',
        columns: [
          AdminColumn(
              'User',
              flex: 2,
              (d) => Text(ownerName(d['userId']),
                  maxLines: 1, overflow: TextOverflow.ellipsis)),
          AdminColumn(
              'Design',
              flex: 3,
              (d) => Text(
                  [d['style'], d['roomType']].whereType<String>().join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis)),
          AdminColumn('Rating', width: 100, (d) {
            final up = (d['rating'] as Map?)?['value'] == 'up';
            return Text(up ? 'Liked' : 'Not quite',
                style: ForgeType.ui(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: up ? ForgeColors.olive : ForgeColors.clayDeep));
          }),
          AdminColumn('Reasons · note', flex: 5, (d) {
            final r = (d['rating'] as Map?) ?? const {};
            final reasons = [
              for (final c in (r['reasons'] as List? ?? const []))
                ratingReasons['$c'] ?? '$c'
            ];
            final note = '${r['comment'] ?? ''}';
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (reasons.isNotEmpty)
                    Text(reasons.join(' · '),
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (note.isNotEmpty)
                    Text(note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ForgeType.ui(
                            fontSize: 12.5, color: ForgeColors.inkSoft)),
                ]);
          }),
          AdminColumn(
              'Date',
              width: 80,
              (d) => Text(fmtDate((d['rating'] as Map?)?['ratedAt'],
                  pattern: 'd MMM'))),
        ],
      )),
    ]);
  }
}
