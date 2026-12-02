import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_widgets.dart';

const _keys = [
  ('anthropic', 'Anthropic (Claude)', 'ANTHROPIC_API_KEY'),
  ('openai', 'OpenAI (room renders)', 'OPENAI_API_KEY'),
  ('rapid', 'RapidAPI (IKEA search)', 'RAPID_API_KEY'),
  ('resend', 'Resend (email codes)', 'RESEND_API_KEY'),
  ('google', 'Google sign-in', 'GOOGLE_CLIENT_ID'),
];

const _counts = [
  ('users', 'Users'),
  ('designs', 'Designs'),
  ('images', 'Stored images'),
  ('feedback', 'Feedback'),
  ('support', 'Support messages'),
  ('announcements', 'Announcements'),
  ('ikeaCache', 'IKEA cache'),
];

/// '1 d 2 h', '3 h 12 min', '5 min'.
String uptimeText(num seconds) {
  final s = seconds.toInt();
  final d = s ~/ 86400, h = (s % 86400) ~/ 3600, m = (s % 3600) ~/ 60;
  if (d > 0) return '$d d $h h';
  if (h > 0) return '$h h $m min';
  return '$m min';
}

/// Database, uptime, version, which keys are configured (never their values),
/// the Anthropic key expiry countdown and collection counts.
class SystemScreen extends StatefulWidget {
  const SystemScreen({super.key, this.now});

  /// Injected in tests; the clock otherwise.
  final DateTime? now;

  @override
  State<SystemScreen> createState() => _SystemScreenState();
}

class _SystemScreenState extends State<SystemScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = true;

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
      final data = await context.read<AdminApi>().get('/api/admin/system');
      if (mounted) setState(() => _data = data);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return AdminPage(children: [
      AdminPageHeader(eyebrow: 'Monitor', title: 'System status', actions: [
        PillButton(label: 'Refresh', icon: Icons.refresh, style: PillStyle.outline, busy: _loading, onPressed: _load),
      ]),
      if (_error != null) ...[ErrorPanel(message: _error!, onRetry: _load), const SizedBox(height: 20)],
      if (d == null && _loading) const LoadingPanel(),
      if (d != null) ..._content(d),
    ]);
  }

  List<Widget> _content(Map<String, dynamic> d) {
    final now = widget.now ?? DateTime.now();
    final expires = DateTime.tryParse('${d['keyExpires']}');
    final days = expires?.difference(DateUtils.dateOnly(now)).inDays;
    final keys = (d['keys'] as Map?) ?? const {};
    final counts = d['counts'] as Map?;
    final db = '${d['db'] ?? 'unknown'}';
    return [
      if (expires != null && days != null) ...[_ExpiryBanner(expires: expires, days: days), const SizedBox(height: 20)],
      Wrap(spacing: 16, runSpacing: 16, children: [
        _Stat('Database',
            StateChip(db[0].toUpperCase() + db.substring(1), db == 'connected' ? ChipTone.ok : ChipTone.critical)),
        _Stat('Uptime', Text(uptimeText((d['uptimeSec'] as num?) ?? 0), style: _value)),
        _Stat('Backend version', Text('${d['version'] ?? ''}', style: _value)),
      ]),
      const SizedBox(height: 20),
      AdminCard(
        title: 'API keys',
        trailing: Text('Values never leave the server.', style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
        child: Column(children: [
          for (final (key, label, env) in _keys)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ForgeColors.line))),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
                    Text(env, style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
                  ]),
                ),
                keys[key] == true
                    ? const StateChip('Configured', ChipTone.ok)
                    : const StateChip('Not configured', ChipTone.critical),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 20),
      AdminCard(
        child: Text('Bayarcash: ${d['bayarcash'] ?? 'not configured'}',
            style: ForgeType.ui(fontSize: 14, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
      ),
      const SizedBox(height: 20),
      AdminCard(
        title: 'Collections',
        child: counts == null
            ? Text('Counts are unavailable while the database is disconnected.',
                style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft))
            : Wrap(spacing: 32, runSpacing: 16, children: [
                for (final (key, label) in _counts)
                  SizedBox(
                    width: 130,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      eyebrowText(label),
                      const SizedBox(height: 4),
                      Text(NumberFormat.decimalPattern().format((counts[key] as num?) ?? 0), style: _value),
                    ]),
                  ),
              ]),
      ),
    ];
  }
}

final _value = ForgeType.display(fontSize: 24, color: ForgeColors.ink);

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 220,
        child: AdminCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            eyebrowText(label),
            const SizedBox(height: 8),
            SizedBox(height: 32, child: Align(alignment: Alignment.centerLeft, child: value)),
          ]),
        ),
      );
}

class _ExpiryBanner extends StatelessWidget {
  const _ExpiryBanner({required this.expires, required this.days});
  final DateTime expires;
  final int days;

  @override
  Widget build(BuildContext context) {
    final date = DateFormat('d MMM yyyy').format(expires);
    final (bg, fg) = days <= 14
        ? (AdminTones.criticalBg, AdminTones.criticalFg)
        : days <= 60
            ? (AdminTones.warningBg, AdminTones.warningFg)
            : (ForgeColors.chalk, ForgeColors.ink);
    final text = days < 0
        ? 'The Anthropic API key expired on $date. Design analysis stops working until it is replaced.'
        : 'The Anthropic API key expires in $days days, on $date. Renew it before then.';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(Icons.key_outlined, color: fg, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: ForgeType.ui(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg))),
      ]),
    );
  }
}
