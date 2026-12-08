import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/design_rating.dart';
import '../../utils/constants.dart';
import '../../utils/price_format.dart';
import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// "4.2 × 3.6 × 2.8 m" from the dimensions that are set; null when none are.
String? sizeText(Map? dimensions) {
  String n(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';
  final parts = [
    for (final k in const ['lengthM', 'widthM', 'heightM'])
      if (dimensions?[k] is num) n(dimensions![k] as num),
  ];
  return parts.isEmpty ? null : '${parts.join(' × ')} m';
}

/// Designs: filter by style, room and date; detail shows the whole report.
class DesignsScreen extends StatefulWidget {
  const DesignsScreen({super.key});

  @override
  State<DesignsScreen> createState() => _DesignsScreenState();
}

class _DesignsScreenState extends State<DesignsScreen> with PagedList<DesignsScreen> {
  String _style = '';
  String _room = '';
  DateTimeRange? _range;
  String? _sortKey;
  bool _asc = true;
  Json? _selected;
  Json? _detail;
  bool _busy = false;

  static final _day = DateFormat('yyyy-MM-dd');

  @override
  String get listPath => '/api/admin/designs';

  @override
  Map<String, String> get listQuery => {
        'style': _style,
        'roomType': _room,
        'from': _range == null ? '' : _day.format(_range!.start),
        'to': _range == null ? '' : _day.format(_range!.end),
      };

  @override
  void initState() {
    super.initState();
    reload();
  }

  void _sort(String key) => setState(() {
        _asc = _sortKey == key ? !_asc : true;
        _sortKey = key;
      });

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: now,
      initialDateRange: _range,
    );
    if (picked == null) return;
    setState(() => _range = picked);
    reload();
  }

  Future<void> _select(Json row) async {
    setState(() {
      _selected = row;
      _detail = null;
    });
    try {
      final res = await api.get('/api/admin/designs/${row['_id']}');
      if (mounted && _selected?['_id'] == row['_id']) {
        setState(() => _detail = (res['design'] as Map).cast<String, dynamic>());
      }
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    }
  }

  Future<void> _delete() async {
    final d = _selected!;
    final ok = await confirmDestructive(
      context,
      title: 'Delete this design?',
      body: '“${d['title'] ?? 'Untitled'}” and its stored render and room photo are removed for good. '
          'The owner loses it from their history.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await api.delete('/api/admin/designs/${d['_id']}');
      removeItem(d['_id']);
      if (mounted) setState(() => _selected = null);
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Manage', title: 'Designs', actions: [ExportButton('designs')]),
      FilterBar(children: [
        FilterDropdown(
          value: _style,
          options: [('', 'All styles'), for (final s in AppConstants.designStyles) (s, s)],
          onChanged: (v) {
            setState(() => _style = v);
            reload();
          },
        ),
        FilterDropdown(
          value: _room,
          options: [('', 'All rooms'), for (final r in AppConstants.roomTypes) (r, r)],
          onChanged: (v) {
            setState(() => _room = v);
            reload();
          },
        ),
        PillButton(
          label: range == null
              ? 'Any date'
              : '${DateFormat('d MMM').format(range.start)} – ${DateFormat('d MMM').format(range.end)}',
          icon: Icons.date_range_outlined,
          style: PillStyle.outline,
          onPressed: _pickRange,
        ),
        if (range != null)
          TextButton(
            onPressed: () {
              setState(() => _range = null);
              reload();
            },
            style: TextButton.styleFrom(foregroundColor: ForgeColors.clay, minimumSize: const Size(44, 44)),
            child: const Text('Clear dates'),
          ),
      ]),
      TableDetailLayout(
        table: listOr(AdminTable<Json>(
          rows: items,
          idOf: (d) => '${d['_id']}',
          page: page,
          total: total,
          limit: limit,
          onPage: (p) => reload(toPage: p),
          sortKey: _sortKey,
          sortAscending: _asc,
          onSort: _sort,
          selected: _selected?['_id']?.toString(),
          onSelect: _select,
          emptyText: 'No designs match these filters.',
          columns: [
            AdminColumn('Palette', width: 100, (d) => PaletteStrip(paletteColors(d['colorPalette']))),
            AdminColumn('Design', key: 'title', flex: 4, sortValue: (d) => '${d['title']}'.toLowerCase(), (d) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${d['title'] ?? 'Untitled'}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${d['roomType'] ?? ''}', style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
              ]);
            }),
            AdminColumn(
                'Style',
                key: 'style',
                width: 116,
                sortValue: (d) => '${d['style'] ?? ''}',
                (d) => Text('${d['style'] ?? ''}')),
            AdminColumn(
                'Owner', flex: 2, (d) => Text(ownerName(d['userId']), maxLines: 1, overflow: TextOverflow.ellipsis)),
            AdminColumn('Render', width: 96, (d) {
              return '${d['generatedImageUrl'] ?? ''}'.isEmpty
                  ? const StateChip('Text only', ChipTone.neutral)
                  : const StateChip('Rendered', ChipTone.ok);
            }),
            AdminColumn(
                'Created',
                key: 'created',
                width: 104,
                sortValue: (d) => '${d['createdAt']}',
                (d) => Text(fmtDate(d['createdAt']))),
          ],
        )),
        detail: _selected == null ? null : _detailPanel(),
        placeholder: 'Select a design to see its report.',
      ),
    ]);
  }

  Widget _image(Object? url, double height) {
    final src = '${url ?? ''}';
    if (src.isEmpty) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        src,
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          height: height,
          color: ForgeColors.chalk,
          alignment: Alignment.center,
          child: Text('Image unavailable', style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
        ),
      ),
    );
  }

  Widget _bullets(String label, Object? list) {
    final lines = (list as List? ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList();
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        eyebrowText(label),
        const SizedBox(height: 6),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('•  $l', style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink, height: 1.4)),
          ),
      ]),
    );
  }

  Widget _detailPanel() {
    final d = {..._selected!, ...?_detail};
    final owner = d['userId'];
    final palette = (d['colorPalette'] as List? ?? const []).cast<Map>();
    final furniture = (d['furniture'] as List? ?? const []).cast<Map>();
    final rawBudget = (d['budgetRm'] as num?)?.toInt();
    final budget = rawBudget != null && rawBudget > 0 ? rawBudget : null;
    final size = sizeText(d['dimensions'] as Map?);
    final rating = d['rating'] as Map?;
    final reasons = (rating?['reasons'] as List? ?? const []).map((c) => ratingReasons['$c'] ?? '$c').join(', ');
    final comment = '${rating?['comment'] ?? ''}';
    final chips = [
      if (size != null) StateChip(size, ChipTone.neutral),
      if (budget != null) StateChip('Budget ${formatRm(budget)}', ChipTone.neutral),
      if (d['isFavourite'] == true) const StateChip('Favourite', ChipTone.neutral),
      if (rating?['value'] == 'up') const StateChip('Rated up', ChipTone.ok),
      if (rating?['value'] == 'down') StateChip('Rated down${reasons.isEmpty ? '' : ' · $reasons'}', ChipTone.warning),
    ];
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _image(d['generatedImageUrl'], 200),
        if ('${d['generatedImageUrl'] ?? ''}'.isNotEmpty) const SizedBox(height: 12),
        Text('${d['title'] ?? 'Untitled'}', style: ForgeType.display(fontSize: 20, color: ForgeColors.ink)),
        Text([d['roomType'], d['style']].whereType<String>().join(' · '),
            style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: chips),
        ],
        if (comment.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(comment, style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
        ],
        if ('${d['roomPhotoUrl'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Room photo: saved, only the owner can see it',
              style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
        ],
        const SizedBox(height: 14),
        DetailLine('Owner', owner is Map ? '${owner['name'] ?? ''} · ${owner['email'] ?? ''}' : ''),
        DetailLine('Created', fmtDate(d['createdAt'], pattern: 'd MMM yyyy, h:mm a')),
        if (palette.isNotEmpty) ...[
          eyebrowText('Colour palette'),
          const SizedBox(height: 6),
          PaletteStrip(paletteColors(palette), width: double.infinity, height: 26),
          const SizedBox(height: 4),
          Text(palette.map((p) => '${p['name']}').join(' · '),
              style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
          const SizedBox(height: 14),
        ],
        if (_detail == null)
          const LoadingPanel()
        else ...[
          if ('${d['vlmAnalysis'] ?? ''}'.isNotEmpty) ...[
            eyebrowText('Analysis'),
            const SizedBox(height: 6),
            Text('${d['vlmAnalysis']}',
                maxLines: 12,
                overflow: TextOverflow.ellipsis,
                style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink, height: 1.45)),
            const SizedBox(height: 14),
          ],
          _bullets('Layout', d['layoutRecommendations']),
          _bullets('Decoration ideas', d['decorationIdeas']),
          if (furniture.isNotEmpty) ..._furniture(furniture, budget),
        ],
        const Divider(height: 24, color: ForgeColors.line),
        Align(
          alignment: Alignment.centerLeft,
          child: PillButton(label: 'Delete design', style: PillStyle.danger, busy: _busy, onPressed: _delete),
        ),
      ]),
    );
  }

  List<Widget> _furniture(List<Map> furniture, int? budget) {
    final prices = [for (final f in furniture) f['price'] as String?];
    final total = formatEstimatedTotal(prices);
    final sum = prices.fold<double>(0, (a, p) => a + (parsePrice(p) ?? 0));
    final heading = total == null
        ? 'Furniture'
        : budget == null
            ? 'Furniture · $total'
            : 'Furniture · $total of ${formatRm(budget)}';
    return [
      eyebrowText(heading),
      if (total != null && budget != null && budget > 0) ...[
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: (sum / budget).clamp(0, 1).toDouble(),
          minHeight: 4,
          color: checkBudget(budget, prices)?.over ?? false ? ForgeColors.clay : ForgeColors.ink,
          backgroundColor: ForgeColors.chalk,
        ),
      ],
      const SizedBox(height: 8),
      for (final f in furniture)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: '${f['imageUrl'] ?? ''}'.isEmpty
                  ? Container(width: 34, height: 34, color: ForgeColors.chalk)
                  : Image.network(
                      '${f['imageUrl']}',
                      width: 34,
                      height: 34,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(width: 34, height: 34, color: ForgeColors.chalk),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${f['name'] ?? ''}',
                    style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink, fontWeight: FontWeight.w600)),
                Text(
                  [
                    if ('${f['price'] ?? ''}'.isNotEmpty) showPrice('${f['price']}'),
                    if ('${f['retailer'] ?? ''}'.isNotEmpty) '${f['retailer']}',
                  ].join(' · '),
                  style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft),
                ),
                if ((f['alternatives'] as List?)?.isNotEmpty ?? false)
                  Text(
                      '${(f['alternatives'] as List).length} alternative${(f['alternatives'] as List).length == 1 ? '' : 's'}',
                      style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
              ]),
            ),
            if (f['bought'] == true) const StateChip('Bought', ChipTone.ok),
          ]),
        ),
      const SizedBox(height: 10),
    ];
  }
}
