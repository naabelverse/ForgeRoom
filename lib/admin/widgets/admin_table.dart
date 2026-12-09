import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../download_stub.dart' if (dart.library.js_interop) '../download_web.dart';
import 'admin_widgets.dart';

/// One table column: a header and how to draw / sort a row's cell.
class AdminColumn<T> {
  const AdminColumn(this.label, this.cell,
      {this.key, this.sortValue, this.flex = 2, this.width, this.alignEnd = false});
  final String label;
  final Widget Function(T row) cell;

  /// Set to make the header sortable.
  final String? key;
  final Comparable<Object>? Function(T row)? sortValue;
  final int flex;

  /// Fixed width instead of [flex]. Fixed columns (dates, counts, chips) are centred, header and
  /// cells alike; flex columns (names, messages) stay left.
  final double? width;
  final bool alignEnd;
}

/// Sortable headers, tabular figures, hover tint, the selected row in clay
/// tint with a 3 px clay left edge, and a pager. Sorting applies to the
/// loaded page.
class AdminTable<T> extends StatelessWidget {
  const AdminTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.idOf,
    required this.page,
    required this.total,
    this.limit = 20,
    this.sortKey,
    this.sortAscending = true,
    this.onSort,
    this.onSelect,
    this.selected,
    this.onPage,
    this.emptyText = 'Nothing here yet.',
  });

  final List<AdminColumn<T>> columns;
  final List<T> rows;
  final String Function(T row) idOf;
  final int page;
  final int total;
  final int limit;
  final String? sortKey;
  final bool sortAscending;
  final ValueChanged<String>? onSort;
  final ValueChanged<T>? onSelect;

  /// The selected row's id.
  final String? selected;
  final ValueChanged<int>? onPage;
  final String emptyText;

  List<T> get _sorted {
    final col = columns.where((c) => c.key != null && c.key == sortKey).firstOrNull;
    if (col?.sortValue == null) return rows;
    final out = [...rows];
    out.sort((a, b) {
      final x = col!.sortValue!(a);
      final y = col.sortValue!(b);
      final r = x == null ? (y == null ? 0 : 1) : (y == null ? -1 : x.compareTo(y));
      return sortAscending ? r : -r;
    });
    return out;
  }

  /// Every header and cell sits left (the action column, [AdminColumn.alignEnd], right), so each
  /// column reads as one straight edge.
  Widget _cell(AdminColumn<T> c, Widget child) {
    // Cells that can fill to their right edge would touch the next column: a right-aligned one and
    // a flex one whose text ellipsizes ("Noor AzamiGoogle"). Fixed columns are sized with slack,
    // and a gap inside them overflows their chips.
    final gap = (c.alignEnd || c.width == null) && !identical(c, columns.last) ? 16.0 : 0.0;
    final aligned = Padding(
      padding: EdgeInsets.only(right: gap),
      child: Align(alignment: c.alignEnd ? Alignment.centerRight : Alignment.centerLeft, child: child),
    );
    return c.width != null ? SizedBox(width: c.width, child: aligned) : Expanded(flex: c.flex, child: aligned);
  }

  /// Fixed widths, 90 px per flex column, 16 px gaps and the row padding: below this the flex columns
  /// would squeeze to nothing (Generations' User at 1024 px), so the table scrolls sideways instead.
  double get _minWidth =>
      32 + columns.fold<double>(0, (s, c) => s + (c.width ?? 90) + (c.width == null || c.alignEnd ? 16 : 0));

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final min = _minWidth;
        if (box.maxWidth >= min) return _table();
        return SingleChildScrollView(
            scrollDirection: Axis.horizontal, child: SizedBox(width: min, child: _table()));
      });

  Widget _table() {
    final head = ForgeType.ui(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 1, color: ForgeColors.inkSoft);
    final first = total == 0 ? 0 : (page - 1) * limit + 1;
    final last = ((page - 1) * limit + rows.length).clamp(0, total);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ForgeColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ForgeColors.line))),
          child: Row(children: [
            for (final c in columns)
              _cell(
                c,
                c.key == null || onSort == null
                    ? Text(c.label.toUpperCase(), style: head)
                    : InkWell(
                        onTap: () => onSort!(c.key!),
                        splashFactory: NoSplash.splashFactory,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(c.label.toUpperCase(),
                              style: head.copyWith(color: sortKey == c.key ? ForgeColors.ink : null)),
                          if (sortKey == c.key)
                            Icon(sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
                                size: 13, color: ForgeColors.ink),
                        ]),
                      ),
              ),
          ]),
        ),
        if (rows.isEmpty) EmptyPanel(emptyText),
        for (final r in _sorted) _row(r),
        // No pager on a table that never pages (Styles shows every row).
        if (onPage != null)
          Container(
            height: 52,
            padding: const EdgeInsets.only(left: 16, right: 6),
            child: Row(children: [
              Expanded(
                child: Text(total == 0 ? '' : '$first–$last of $total',
                    style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft, fontFeatures: ForgeType.tabular)),
              ),
              IconButton(
                tooltip: 'Previous page',
                onPressed: page > 1 && onPage != null ? () => onPage!(page - 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Next page',
                onPressed: last < total && onPage != null ? () => onPage!(page + 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _row(T r) {
    final id = idOf(r);
    final isSelected = id == selected;
    return Material(
      color: isSelected ? ForgeColors.clayTint : Colors.transparent,
      child: InkWell(
        key: Key('row-$id'),
        onTap: onSelect == null ? null : () => onSelect!(r),
        hoverColor: ForgeColors.ink.withValues(alpha: 0.03),
        splashFactory: NoSplash.splashFactory,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.fromLTRB(13, 8, 16, 8),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: isSelected ? ForgeColors.clay : Colors.transparent, width: 3),
              bottom: const BorderSide(color: ForgeColors.line),
            ),
          ),
          child: DefaultTextStyle.merge(
            style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.ink, fontFeatures: ForgeType.tabular),
            child: Row(children: [for (final c in columns) _cell(c, c.cell(r))]),
          ),
        ),
      ),
    );
  }
}

/// Table (8/12) and detail panel (4/12) side by side; stacked below 1100 px.
class TableDetailLayout extends StatelessWidget {
  const TableDetailLayout(
      {super.key, required this.table, this.detail, this.placeholder = 'Select a row to see details.'});
  final Widget table;
  final Widget? detail;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final side = detail ?? AdminCard(child: EmptyPanel(placeholder));
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 1100) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (detail != null) ...[detail!, const SizedBox(height: 20)],
          table,
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(flex: 8, child: table),
        const SizedBox(width: 20),
        Expanded(flex: 4, child: side),
      ]);
    });
  }
}

/// Asks before a destructive action. True only when confirmed.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
  bool destructive = true, // false: a plain clay confirm, for actions that only add (Grant Pro)
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ForgeColors.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title, style: ForgeType.display(fontSize: 22, color: ForgeColors.ink)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Text(body, style: ForgeType.ui(fontSize: 14, color: ForgeColors.ink, height: 1.45)),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          style: TextButton.styleFrom(foregroundColor: ForgeColors.ink, minimumSize: const Size(64, 44)),
          child: const Text('Cancel'),
        ),
        PillButton(
            label: confirmLabel,
            style: destructive ? PillStyle.destructive : PillStyle.primary,
            onPressed: () => Navigator.of(ctx).pop(true)),
      ],
    ),
  );
  return ok ?? false;
}

void showAdminSnack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

/// Loads one page of a `{ items, total, page, limit }` list endpoint.
mixin PagedList<W extends StatefulWidget> on State<W> {
  String get listPath;
  Map<String, String> get listQuery => const {};

  List<Map<String, dynamic>> items = const [];

  /// The whole response, for extra fields such as feedback `stats`.
  Map<String, dynamic> listBody = const {};
  int total = 0;
  int page = 1;
  int limit = 20;
  bool loading = true;
  String? listError;

  AdminApi get api => context.read<AdminApi>();

  Future<void> reload({int toPage = 1}) async {
    setState(() {
      loading = true;
      listError = null;
    });
    try {
      final body = await api.get(listPath, {...listQuery, 'page': '$toPage'});
      if (!mounted) return;
      setState(() {
        listBody = body;
        items = (body['items'] as List? ?? const []).cast<Map<String, dynamic>>();
        total = (body['total'] as num?)?.toInt() ?? 0;
        limit = (body['limit'] as num?)?.toInt() ?? 20;
        page = toPage;
      });
    } on AdminApiException catch (e) {
      if (mounted) setState(() => listError = e.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  /// Merges [item] into the loaded row with the same `_id`.
  void replaceItem(Map<String, dynamic> item) => setState(() {
        items = [
          for (final i in items) i['_id'] == item['_id'] ? {...i, ...item} : i
        ];
      });

  void removeItem(Object? id) => setState(() {
        items = [
          for (final i in items)
            if (i['_id'] != id) i
        ];
        total = total > 0 ? total - 1 : 0;
      });

  /// The table, or loading / error states around it.
  Widget listOr(Widget table) {
    if (listError != null && items.isEmpty) return ErrorPanel(message: listError!, onRetry: () => reload(toPage: page));
    if (loading && items.isEmpty) return const LoadingPanel();
    return Stack(children: [
      table,
      if (loading)
        const Positioned(
            left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 2, color: ForgeColors.clay)),
    ]);
  }
}

/// Downloads `/api/admin/export/<kind>` as `<kind>-YYYY-MM-DD.csv`, with [query] as its filters.
class ExportButton extends StatefulWidget {
  const ExportButton(this.kind, {super.key, this.query});
  final String kind;
  final Map<String, String>? query;

  @override
  State<ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<ExportButton> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final csv = await context.read<AdminApi>().getText('/api/admin/export/${widget.kind}', widget.query);
      downloadText('${widget.kind}-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.csv', csv);
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PillButton(
      label: 'Export CSV', icon: Icons.download_outlined, style: PillStyle.outline, busy: _busy, onPressed: _export);
}

/// A compact 44 px dropdown for list filters.
class FilterDropdown extends StatefulWidget {
  const FilterDropdown({super.key, required this.value, required this.options, required this.onChanged});
  final String value;
  final List<(String value, String label)> options;
  final ValueChanged<String> onChanged;

  @override
  State<FilterDropdown> createState() => _FilterDropdownState();
}

class _FilterDropdownState extends State<FilterDropdown> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    // Focus shows as a clay border (like the search field), not the default grey fill.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (f) => setState(() => _focused = f),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(ForgeRadius.control),
          border: Border.all(color: _focused ? ForgeColors.clay : ForgeColors.line),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: widget.value,
            focusColor: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            dropdownColor: ForgeColors.paper,
            style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.ink),
            items: [for (final (v, label) in widget.options) DropdownMenuItem(value: v, child: Text(label))],
            onChanged: (v) => widget.onChanged(v ?? ''),
          ),
        ),
      ),
    );
  }
}

/// A row of filters above a table.
class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: children),
      );
}

/// Label on the left, value on the right, a fine line above, for detail panels.
class DetailLine extends StatelessWidget {
  const DetailLine(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final shown = value.isEmpty ? '—' : value;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.only(top: 12),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: ForgeColors.line))),
      child: Row(children: [
        eyebrowText(label),
        const SizedBox(width: 16),
        Expanded(
          // Flutter web leaves SelectableText empty for screen readers without a semanticsLabel.
          child: SelectableText(shown,
              semanticsLabel: '$label: $shown',
              textAlign: TextAlign.end,
              style: ForgeType.ui(fontSize: 14, color: ForgeColors.ink)),
        ),
      ]),
    );
  }
}

/// The user's photo ([url]: Google or uploaded), or their initials in a clay-tint circle.
class UserAvatar extends StatelessWidget {
  const UserAvatar(this.name, {super.key, this.url, this.size = 32});
  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = Text(parts.take(2).map((p) => p[0].toUpperCase()).join(),
        style: ForgeType.ui(fontSize: size * 0.38, fontWeight: FontWeight.w700, color: ForgeColors.clayDeep));
    final photo = url ?? '';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(color: ForgeColors.clayTint, shape: BoxShape.circle),
      child: photo.isEmpty
          ? initials
          : Image.network(photo, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => initials),
    );
  }
}
