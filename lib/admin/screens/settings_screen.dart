import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// Settings: switches that take effect without a redeploy (AI pause, render
/// quality, alert emails, sandbox payment testers). Plan numbers and alert rules are shown but stay in
/// code: the Terms promise the numbers.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _message = TextEditingController();
  final _budget = TextEditingController();
  final _testerEmail = TextEditingController();
  Json? _body;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _message.dispose();
    _budget.dispose();
    _testerEmail.dispose();
    super.dispose();
  }

  void _show(Json body) => setState(() {
        _body = body;
        _error = null;
        _message.text = '${(body['settings'] as Map)['pauseMessage'] ?? ''}';
        final b = (body['settings'] as Map)['aiBudget'];
        _budget.text = b is num ? b.toStringAsFixed(2) : '';
      });

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final body = await context.read<AdminApi>().get('/api/admin/settings');
      if (mounted) _show(body);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save(Json change) async {
    setState(() => _busy = true);
    try {
      final body = await context.read<AdminApi>().patch('/api/admin/settings', change);
      if (mounted) {
        _show(body);
        showAdminSnack(context, 'Settings saved.');
      }
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveBudget() async {
    final v = double.tryParse(_budget.text.trim());
    // Cents only, like the server: 10.555 gets this clear message instead of the server's.
    if (v == null || !(v > 0 && v <= 1000) || (v * 100 - (v * 100).round()).abs() > 1e-6) {
      showAdminSnack(context, 'Enter an amount like 10 or 12.50');
      return;
    }
    await _save({'aiBudget': v});
  }

  Future<void> _testAlert() async {
    setState(() => _busy = true);
    try {
      final body = await context.read<AdminApi>().post('/api/admin/settings/test-alert', {});
      if (mounted) showAdminSnack(context, 'Test email sent to ${(body['sentTo'] as List).join(', ')}.');
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Adds (email given) or removes a sandbox payment tester.
  Future<void> _editTester({String? add, String? remove}) async {
    if (add != null && add.trim().isEmpty) {
      showAdminSnack(context, 'Enter an email address');
      return;
    }
    setState(() => _busy = true);
    try {
      final api = context.read<AdminApi>();
      final body = add != null
          ? await api.post('/api/admin/settings/pay-testers', {'email': add.trim()})
          : await api.deleteJson('/api/admin/settings/pay-testers/${Uri.encodeComponent(remove!)}');
      if (mounted) {
        _show(body);
        if (add != null) _testerEmail.clear();
        showAdminSnack(context, add != null ? '${add.trim().toLowerCase()} can now buy a pass.' : '$remove removed.');
      }
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _payTestersCard(TextStyle title, TextStyle muted) {
    final t = (_body!['payTesters'] as Map? ?? const {}).cast<String, dynamic>();
    final env = t['env'] as String?;
    final server = (t['server'] as List? ?? const []).cast<String>();
    final added = (t['added'] as List? ?? const []).cast<String>();
    Widget line(String email, Widget trailing) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            Expanded(child: Text(email, style: ForgeType.ui(fontSize: 14, color: ForgeColors.ink))),
            trailing,
          ]),
        );
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Payment testers', style: title)),
          StateChip(env == null ? 'Off' : env.toUpperCase(), env == 'production' ? ChipTone.ok : ChipTone.neutral),
        ]),
        const SizedBox(height: 4),
        Text(
            env == 'production'
                ? 'Bayarcash is live, so every account can buy a pass. This list is not used.'
                : 'Only these accounts can buy a pass while Bayarcash is in sandbox. A sandbox pass is free, '
                    'and its designs use real AI credit.',
            style: muted),
        const SizedBox(height: 12),
        AdminField(controller: _testerEmail, label: 'Email', hint: 'assessor@example.com'),
        Align(
          alignment: Alignment.centerLeft,
          child: PillButton(
              label: 'Add',
              style: PillStyle.outline,
              onPressed: _busy ? null : () => _editTester(add: _testerEmail.text)),
        ),
        const SizedBox(height: 8),
        for (final e in server) line(e, Text('server', style: muted)),
        for (final e in added)
          line(
              e,
              TextButton(
                onPressed: _busy ? null : () => _editTester(remove: e),
                child: Text('Remove', semanticsLabel: 'Remove $e'),
              )),
        if (server.isEmpty && added.isEmpty) Text('No testers yet.', style: muted),
      ]),
    );
  }

  Future<void> _togglePause(bool pause) async {
    if (pause) {
      final ok = await confirmDestructive(
        context,
        title: 'Pause AI designs?',
        body: 'Nobody can start a new design until you turn it back on. Designs already running finish. '
            'Users see the message on this page.',
        confirmLabel: 'Pause',
      );
      if (!ok || !mounted) return;
    }
    await _save({'aiPaused': pause, 'pauseMessage': _message.text});
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _body == null) return ErrorPanel(message: _error!, onRetry: _load);
    if (_body == null) return const LoadingPanel();
    final s = (_body!['settings'] as Map).cast<String, dynamic>();
    final plan = (_body!['plan'] as Map).cast<String, dynamic>();
    final paused = s['aiPaused'] == true;
    final alertsOn = s['alertsOn'] != false;
    final lastAlert = s['lastAlert'] as Map?;
    final recipients = (_body!['alertRecipients'] as List? ?? const []).join(', ');
    final budget = s['aiBudget'] as num?;
    final cost = _body!['aiCost'] as num?;
    final used = budget == null || cost == null ? 0.0 : cost / budget;
    final muted = ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft, height: 1.45);
    final title = ForgeType.ui(fontSize: 15, fontWeight: FontWeight.w700, color: ForgeColors.ink);
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Manage', title: 'Settings'),
      Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AdminCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('AI designs', style: title),
                      const SizedBox(height: 2),
                      Text(paused ? 'Paused · new designs are blocked' : 'On · users can start new designs',
                          style: muted.copyWith(color: paused ? ForgeColors.danger : ForgeColors.inkSoft)),
                    ]),
                  ),
                  Semantics(
                    label: 'AI designs',
                    child: Switch(
                      value: !paused,
                      activeThumbColor: ForgeColors.forgeCream,
                      activeTrackColor: ForgeColors.olive,
                      onChanged: _busy ? null : (on) => _togglePause(!on),
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                AdminField(
                  controller: _message,
                  label: 'Message users see while paused',
                  hint: 'New designs are paused for a short while. Please try again later.',
                  maxLength: 200,
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PillButton(
                    label: 'Save message',
                    style: PillStyle.outline,
                    onPressed: _busy ? null : () => _save({'pauseMessage': _message.text}),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            AdminCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Monthly AI budget', style: title),
                const SizedBox(height: 12),
                AdminField(controller: _budget, label: 'Monthly AI budget (USD)', hint: '10.00'),
                const SizedBox(height: 4),
                if (budget == null)
                  Text('No budget set: designs are never blocked for cost.', style: muted)
                else if (cost == null)
                  Text('Cost this month is not available right now.', style: muted)
                else ...[
                  Text(
                      '\$${cost.toStringAsFixed(2)} of \$${budget.toStringAsFixed(2)} used this month '
                      '(${(used * 100).floor()}%)',
                      style: muted),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: math.min(1, used).toDouble(),
                    color: used >= 1 ? ForgeColors.danger : ForgeColors.olive,
                    backgroundColor: ForgeColors.olive.withValues(alpha: 0.15),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(spacing: 8, children: [
                  PillButton(label: 'Save budget', style: PillStyle.outline, onPressed: _busy ? null : _saveBudget),
                  if (budget != null)
                    PillButton(
                        label: 'Turn off',
                        style: PillStyle.outline,
                        onPressed: _busy ? null : () => _save({'aiBudget': null})),
                ]),
                const SizedBox(height: 12),
                Text(
                    'Estimated cost, the same as API usage. When it reaches the budget, '
                    'new designs are blocked until the 1st of next month.',
                    style: muted),
              ]),
            ),
            const SizedBox(height: 16),
            _payTestersCard(title, muted),
            const SizedBox(height: 16),
            AdminCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Render quality', style: title),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'low', label: Text('Low')),
                    ButtonSegment(value: 'medium', label: Text('Medium')),
                  ],
                  selected: {'${s['imageQuality']}'},
                  showSelectedIcon: false,
                  onSelectionChanged: _busy ? null : (v) => _save({'imageQuality': v.first}),
                ),
                const SizedBox(height: 10),
                Text(
                    'Medium uses about 9× more image tokens per render and takes about twice as long. '
                    'In the 7 Dec 2026 test, low kept the room just as well.',
                    style: muted),
              ]),
            ),
            const SizedBox(height: 16),
            AdminCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Alert emails', style: title),
                      const SizedBox(height: 2),
                      Text(alertsOn ? 'On · sent to $recipients' : 'Off · no alert emails are sent', style: muted),
                    ]),
                  ),
                  Semantics(
                    label: 'Alert emails',
                    child: Switch(
                      value: alertsOn,
                      activeThumbColor: ForgeColors.forgeCream,
                      activeTrackColor: ForgeColors.olive,
                      onChanged: _busy ? null : (on) => _save({'alertsOn': on}),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Text(
                    lastAlert == null
                        ? 'No alert email sent yet.'
                        : 'Last email: ${fmtDate(lastAlert['at'], pattern: 'd MMM, h:mm a')} · ${lastAlert['title']}',
                    style: muted),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PillButton(
                    label: 'Send a test email',
                    style: PillStyle.outline,
                    onPressed: _busy ? null : _testAlert,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                    'Checked every hour. One email when an alert first shows or gets worse. '
                    'The rules are set in code, the same ones as the Overview\'s Needs attention list.',
                    style: muted),
                const SizedBox(height: 8),
                const DetailLine('Room renders', '3+ failed in 24 hours'),
                const DetailLine('OpenAI credits', 'Run out'),
                const DetailLine('IKEA search quota', '80% used'),
                const DetailLine('Anthropic key', '14 days left'),
                const DetailLine('AI budget', '80% used'),
              ]),
            ),
            const SizedBox(height: 16),
            AdminCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Plan numbers', style: title),
                const SizedBox(height: 4),
                Text('Set in code, because the Terms and the paywall promise them.', style: muted),
                const SizedBox(height: 8),
                DetailLine('Free', '${plan['freeQuota']} designs a month'),
                DetailLine('Pro', '${plan['proQuota']} designs · ${plan['passDays']} days'),
                DetailLine('Price', 'RM ${plan['price']}'),
              ]),
            ),
            if (s['updatedAt'] != null) ...[
              const SizedBox(height: 12),
              Text('Last changed ${fmtDate(s['updatedAt'], pattern: 'd MMM yyyy, h:mm a')}', style: muted),
            ],
          ]),
        ),
      ),
    ]);
  }
}
