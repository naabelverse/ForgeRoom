import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import 'admin_widgets.dart';
import 'charts.dart';

/// Sign-up → Pro for one month's sign-ups: four bars, a gift line and a
/// 6-month conversion trend.
class FunnelCard extends StatefulWidget {
  const FunnelCard({super.key, this.now});

  /// Injected in tests; the clock otherwise.
  final DateTime? now;

  @override
  State<FunnelCard> createState() => _FunnelCardState();
}

class _FunnelCardState extends State<FunnelCard> {
  late DateTime _month;
  Map<String, dynamic>? _data;
  String? _error;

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

  int _req = 0;

  Future<void> _load() async {
    final id = ++_req;
    setState(() {
      _error = null;
      _data = null;
    });
    try {
      final data =
          await context.read<AdminApi>().get('/api/admin/funnel', {'month': DateFormat('yyyy-MM').format(_month)});
      if (mounted && id == _req) setState(() => _data = data);
    } on AdminApiException catch (e) {
      if (mounted && id == _req) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final steps = (d?['steps'] as Map?) ?? const {};
    int n(String k) => ((steps[k] as num?) ?? 0).toInt();
    final counts = [n('signedUp'), n('firstDesign'), n('secondDesign'), n('pro')];
    final top = counts.first;
    final gifted = ((d?['gifted'] as num?) ?? 0).toInt();
    final trend = <num>[
      for (final t in (d?['trend'] as List? ?? const []).cast<Map<String, dynamic>>())
        ((t['signedUp'] as num?) ?? 0) == 0 ? 0.0 : 100 * ((t['pro'] as num?) ?? 0) / (t['signedUp'] as num),
    ];
    const labels = ['Signed up', '1st design', '2nd design', 'Pro'];
    const barArea = 120.0;
    return AdminCard(
      title: 'Sign-up → Pro',
      trailing: MonthStepper(
        month: _month,
        latest: _thisMonth,
        onChanged: (m) {
          setState(() => _month = m);
          _load();
        },
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_error != null) ErrorPanel(message: _error!, onRetry: _load),
        if (d == null && _error == null) const LoadingPanel(),
        if (d != null && _error == null) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: Column(children: [
                  Text('${counts[i]}', style: ForgeType.display(fontSize: 22, color: ForgeColors.ink)),
                  const SizedBox(height: 6),
                  // A zero bar still shows as a 2px stub so the column reads.
                  Container(
                    height: top == 0 ? 2 : 2 + counts[i] / top * (barArea - 2),
                    width: 56,
                    decoration: BoxDecoration(
                      color: i == 3 ? ForgeColors.clay : ForgeColors.olive,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(labels[i], style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft)),
                ]),
              ),
          ]),
          if (gifted > 0) ...[
            const SizedBox(height: 14),
            Text('+ $gifted more got Pro as a gift from an admin (not counted)',
                style: ForgeType.ui(fontSize: 12.5, color: ForgeColors.inkSoft)),
          ],
          const SizedBox(height: 16),
          Text('Sign-up → Pro %, last 6 months', style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
          const SizedBox(height: 6),
          Sparkline(trend, color: ForgeColors.clay, height: 36),
        ],
      ]),
    );
  }
}
