import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../utils/price_format.dart';
import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// "in 21 h", "in 40 min" under an hour, "expiring" once past.
String expiresText(DateTime expiresAt, DateTime now) {
  final left = expiresAt.difference(now);
  if (left.isNegative) return 'expiring';
  return left.inMinutes < 60
      ? 'in ${left.inMinutes} min'
      : 'in ${left.inHours} h';
}

/// IKEA searches saved for 24 h: quota tiles, one row per word, clear actions.
class IkeaCacheScreen extends StatefulWidget {
  const IkeaCacheScreen({super.key, this.now});

  /// Injected in tests; the clock otherwise.
  final DateTime? now;

  @override
  State<IkeaCacheScreen> createState() => _IkeaCacheScreenState();
}

class _IkeaCacheScreenState extends State<IkeaCacheScreen> {
  Map<String, dynamic>? _ikea;
  List<Map<String, dynamic>>? _items;
  String? _error;
  String? _open;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<AdminApi>();
    setState(() => _error = null);
    try {
      final month = DateFormat('yyyy-MM').format(_now);
      final usage = await api.get('/api/admin/usage', {'month': month});
      final cache = await api.get('/api/admin/ikea-cache');
      if (!mounted) return;
      setState(() {
        _ikea = (usage['ikea'] as Map?)?.cast<String, dynamic>() ?? {};
        _items =
            (cache['items'] as List? ?? const []).cast<Map<String, dynamic>>();
      });
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// [keyword] null clears every word.
  Future<void> _clear(String? keyword) async {
    final api = context.read<AdminApi>();
    final left = (((_ikea?['quota'] as num?) ?? 250) -
            ((_ikea?['used'] as num?) ?? 0))
        .clamp(0, 1 << 30)
        .toInt();
    final ok = await confirmDestructive(
      context,
      title:
          keyword == null ? 'Clear all saved searches?' : 'Clear “$keyword”?',
      body: keyword == null
          ? 'The next search for each word calls IKEA again and uses 1 of the $left searches left this month.'
          : 'The next search for this word calls IKEA again and uses 1 of the $left searches left this month.',
      confirmLabel: keyword == null ? 'Clear all' : 'Clear',
    );
    if (!ok || !mounted) return;
    try {
      await api.delete(keyword == null
          ? '/api/admin/ikea-cache'
          : '/api/admin/ikea-cache/${Uri.encodeComponent(keyword)}');
      await _load();
    } on AdminApiException catch (e) {
      if (mounted) {
        showAdminSnack(context, e.message);
        await _load(); // e.g. 404: the row is already gone
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final ikea = _ikea ?? const {};
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Monitor', title: 'IKEA cache'),
      if (_error != null) ...[
        ErrorPanel(message: _error!, onRetry: _load),
        const SizedBox(height: 20)
      ],
      if (items == null && _error == null) const LoadingPanel(),
      if (items != null) ...[
        Wrap(children: [
          _Tile('Quota used', '${ikea['used'] ?? 0} / ${ikea['quota'] ?? 250}',
              DateFormat('MMMM yyyy').format(_now)),
          _Tile('Saved words', '${items.length}', 'kept 24 h each'),
          _Tile('Cache hits', '${ikea['cached'] ?? 0}',
              'searches that used no quota'),
        ]),
        const SizedBox(height: 20),
        AdminCard(
          title: 'Saved searches',
          trailing: items.isEmpty
              ? null
              : PillButton(
                  label: 'Clear all',
                  style: PillStyle.danger,
                  onPressed: () => _clear(null)),
          child: items.isEmpty
              ? const EmptyPanel(
                  'No saved searches. Each IKEA search is saved here for 24 hours.')
              : Column(children: [for (final i in items) _row(i)]),
        ),
      ],
    ]);
  }

  Widget _row(Map<String, dynamic> i) {
    final k = '${i['keyword']}';
    final open = _open == k;
    final products =
        (i['products'] as List? ?? const []).cast<Map<String, dynamic>>();
    final expires = DateTime.tryParse('${i['expiresAt']}');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        onTap: () => setState(() => _open = open ? null : k),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(open ? Icons.expand_less : Icons.expand_more,
                size: 18, color: ForgeColors.inkSoft),
            const SizedBox(width: 8),
            Expanded(
                flex: 3,
                child: Text(k,
                    style: ForgeType.ui(
                        fontSize: 14, fontWeight: FontWeight.w600))),
            Expanded(flex: 2, child: Text(i['productCount'] == 1 ? '1 product' : '${i['productCount']} products')),
            Expanded(
                flex: 2,
                child: Text(fmtDate(i['cachedAt'], pattern: 'd MMM, h:mm a'))),
            Expanded(
                flex: 2,
                child: Text(expires == null ? '' : expiresText(expires, _now))),
            PillButton(
                key: Key('clear-$k'),
                label: 'Clear',
                style: PillStyle.danger,
                onPressed: () => _clear(k)),
          ]),
        ),
      ),
      if (open)
        Padding(
          padding: const EdgeInsets.fromLTRB(26, 4, 0, 12),
          child: products.isEmpty
              ? Text('No IKEA results; the app shows a search link instead.',
                  style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft))
              : Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [for (final p in products) _Product(p)]),
        ),
      const Divider(height: 1, color: ForgeColors.line),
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
        width: 240,
        padding: const EdgeInsets.fromLTRB(0, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          eyebrowText(label),
          const SizedBox(height: 6),
          Text(value,
              style: ForgeType.display(fontSize: 28, color: ForgeColors.ink)),
          Text(sub,
              style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
        ]),
      );
}

class _Product extends StatelessWidget {
  const _Product(this.p);
  final Map<String, dynamic> p;

  @override
  Widget build(BuildContext context) {
    final image = '${p['image'] ?? ''}';
    return SizedBox(
      width: 120,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 70,
          width: 120,
          child: image.isEmpty
              ? const ColoredBox(color: ForgeColors.chalk)
              : Image.network(image,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: ForgeColors.chalk)),
        ),
        const SizedBox(height: 4),
        Text('${p['name']}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ForgeType.ui(fontSize: 12.5)),
        Text(showPrice('${p['price'] ?? ''}'),
            style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
      ]),
    );
  }
}
