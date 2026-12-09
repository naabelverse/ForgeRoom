import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/style_catalog.dart';
import '../../utils/style_images.dart';
import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// Share of ratings that are 👍, rounded; null when nothing is rated yet.
int? likedPercent(int up, int down) => up + down == 0 ? null : (100 * up / (up + down)).round();

int _n(Map<String, dynamic> r, String k) => (r[k] as num?)?.toInt() ?? 0;

/// The style with the most designs; null when no style has any. Ties go to the earlier row.
String? mostUsed(List<Map<String, dynamic>> rows) {
  String? best;
  var most = 0;
  for (final r in rows) {
    if (_n(r, 'designs') > most) {
      most = _n(r, 'designs');
      best = '${r['name']}';
    }
  }
  return best;
}

/// (best, worst) liked among rows with at least 3 ratings; ties go to the earlier row.
(String?, String?) likedExtremes(List<Map<String, dynamic>> rows) {
  String? best, worst;
  var hi = -1, lo = 101;
  for (final r in rows) {
    final p = _n(r, 'up') + _n(r, 'down') >= 3 ? likedPercent(_n(r, 'up'), _n(r, 'down')) : null;
    if (p == null) continue;
    if (p > hi) {
      hi = p;
      best = '${r['name']}';
    }
    if (p < lo) {
      lo = p;
      worst = '${r['name']}';
    }
  }
  return (best, worst);
}

/// Every style with its design count and ratings, and a hide / show switch.
class StylesScreen extends StatefulWidget {
  const StylesScreen({super.key});

  @override
  State<StylesScreen> createState() => _StylesScreenState();
}

class _StylesScreenState extends State<StylesScreen> {
  List<Map<String, dynamic>>? _rows;
  Set<String> _hidden = {};
  String? _error;
  String? _busy;
  String _sortKey = 'designs';
  bool _asc = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _apply(Map<String, dynamic> body) {
    _rows = (body['styles'] as List? ?? const []).cast<Map<String, dynamic>>();
    _hidden = {...(body['hidden'] as List? ?? const []).cast<String>()};
  }

  Future<void> _load() async {
    final api = context.read<AdminApi>();
    setState(() => _error = null);
    try {
      final body = await api.get('/api/admin/styles');
      if (mounted) setState(() => _apply(body));
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _toggle(String name) async {
    final api = context.read<AdminApi>();
    final hide = !_hidden.contains(name);
    if (hide) {
      final ok = await confirmDestructive(
        context,
        title: 'Hide $name from users?',
        body: 'It goes away from Explore, the style picker, the Surprise wheel and Home. '
            'Designs already made with $name keep it and can still be edited. '
            'Users with $name as their default style pick a style themselves instead.',
        confirmLabel: 'Hide',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = name);
    try {
      final body = await api.patch('/api/admin/styles/${Uri.encodeComponent(name)}', {'hidden': hide});
      if (mounted) setState(() => _apply(body));
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  void _sort(String key) => setState(() {
        _asc = key == _sortKey ? !_asc : key == 'name';
        _sortKey = key;
      });

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Manage', title: 'Styles'),
      if (_error != null) ...[ErrorPanel(message: _error!, onRetry: _load), const SizedBox(height: 20)],
      if (rows == null && _error == null) const LoadingPanel(),
      if (rows != null) ...[_tiles(rows), const SizedBox(height: 20), _table(rows)],
    ]);
  }

  Widget _tiles(List<Map<String, dynamic>> rows) {
    final used = mostUsed(rows);
    final (best, worst) = likedExtremes(rows);
    Map<String, dynamic>? row(String? n) => n == null ? null : rows.firstWhere((r) => r['name'] == n);
    String liked(String? n) {
      final r = row(n);
      return r == null ? '' : '${likedPercent(_n(r, 'up'), _n(r, 'down'))}% liked';
    }

    final hidden = rows.where((r) => _hidden.contains(r['name'])).map((r) => '${r['name']}');
    return Wrap(children: [
      _Tile('Shown to users', '${rows.length - hidden.length} / ${rows.length}',
          hidden.isEmpty ? 'All shown' : hidden.join(', ')),
      _Tile('Most used', used ?? '—', used == null ? '' : plural(_n(row(used)!, 'designs').toInt(), 'design')),
      _Tile('Best liked', best ?? '—', best == null ? 'Not enough ratings yet' : liked(best)),
      _Tile('Least liked', worst ?? '—', worst == null ? 'Not enough ratings yet' : liked(worst)),
    ]);
  }

  Widget _table(List<Map<String, dynamic>> rows) {
    final vibes = {
      for (final e in StyleCatalog.moodSuggestions.entries)
        for (final s in e.value) s: e.key,
    };
    Widget dim(Map<String, dynamic> r, Widget w) => Opacity(opacity: _hidden.contains(r['name']) ? 0.5 : 1, child: w);
    Widget num(Map<String, dynamic> r, String k) => dim(r, Text('${_n(r, k)}'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AdminTable<Map<String, dynamic>>(
        columns: [
          // flex 5 vs Vibe's 2: at flex 3 "Mediterranean" broke mid-word at 1024 px.
          AdminColumn('Style', key: 'name', flex: 5, sortValue: (r) => '${r['name']}', (r) {
            final url = styleImageUrl('${r['name']}', width: 160); // 44 px box at up to 3x, not the 1200 px Explore photo (BK)
            return dim(
                r,
                Row(mainAxisSize: MainAxisSize.min, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      width: 44,
                      height: 32,
                      child: url == null
                          ? const ColoredBox(color: ForgeColors.chalk)
                          : Image.network(url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const ColoredBox(color: ForgeColors.chalk)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text('${r['name']}', style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600))),
                ]));
          }),
          AdminColumn('Vibe', (r) => dim(r, Text(vibes['${r['name']}'] ?? 'No vibe'))),
          AdminColumn(
              'Designs', key: 'designs', width: 100, sortValue: (r) => _n(r, 'designs'), (r) => num(r, 'designs')),
          AdminColumn('👍', key: 'up', width: 56, sortValue: (r) => _n(r, 'up'), (r) => num(r, 'up')),
          AdminColumn('👎', key: 'down', width: 56, sortValue: (r) => _n(r, 'down'), (r) => num(r, 'down')),
          AdminColumn('Liked',
              key: 'liked', width: 80, sortValue: (r) => likedPercent(_n(r, 'up'), _n(r, 'down')) ?? -1, (r) {
            final p = likedPercent(_n(r, 'up'), _n(r, 'down'));
            return dim(r, Text(p == null ? '—' : '$p%'));
          }),
          // Fits the wider "Hidden · Show" pill; 230 starved the Style names at 1024 px.
          AdminColumn('Users see it', width: 150, (r) {
            final name = '${r['name']}';
            final hidden = _hidden.contains(name);
            return FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: PillButton(
                key: Key('toggle-$name'),
                label: hidden ? 'Hidden · Show' : 'Shown · Hide',
                style: hidden ? PillStyle.outline : PillStyle.primary,
                busy: _busy == name,
                onPressed: _busy == null ? () => _toggle(name) : null,
              ),
            );
          }),
        ],
        rows: rows,
        idOf: (r) => '${r['name']}',
        page: 1,
        total: rows.length,
        limit: rows.isEmpty ? 1 : rows.length,
        sortKey: _sortKey,
        sortAscending: _asc,
        onSort: _sort,
      ),
      const SizedBox(height: 12),
      Text('Counts are from saved designs. Deleted designs are not counted.',
          style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft)),
    ]);
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, this.sub);
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) => Container(
        key: Key('tile-$label'),
        width: 260,
        padding: const EdgeInsets.fromLTRB(0, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          eyebrowText(label),
          const SizedBox(height: 6),
          Text(value, style: ForgeType.display(fontSize: 28, color: ForgeColors.ink)),
          Text(sub, style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
        ]),
      );
}
