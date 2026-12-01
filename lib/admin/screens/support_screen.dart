import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

const _topicLabels = {'design': 'My design', 'bug': 'Bug', 'idea': 'Suggestion'};

String topicLabel(Object? topic) => _topicLabels[topic] ?? '$topic';

/// Support: messages sent from the app's Help & support sheet, with topic and
/// status filters, and a detail panel to reply by email and mark resolved.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> with PagedList<SupportScreen> {
  String _topic = '';
  String _resolved = 'false';
  Json? _selected;
  bool _busy = false;

  @override
  String get listPath => '/api/admin/support';

  @override
  Map<String, String> get listQuery => {'topic': _topic, 'resolved': _resolved};

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> _setResolved(bool resolved) async {
    final id = _selected!['_id'];
    setState(() => _busy = true);
    try {
      final res = await api.patch('/api/admin/support/$id', {'resolved': resolved});
      // Only resolvedAt: the response's userId isn't populated.
      final change = {'_id': id, 'resolvedAt': (res['message'] as Map?)?['resolvedAt']};
      replaceItem(change);
      if (mounted) setState(() => _selected = {..._selected!, ...change});
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reply(Json m) async {
    final owner = m['userId'];
    final email = owner is Map ? '${owner['email'] ?? ''}' : '';
    final uri = Uri.parse('mailto:$email'
        '?subject=${Uri.encodeComponent('Re: ForgeRoom support: ${topicLabel(m['topic'])}')}');
    if (!await launchUrl(uri) && mounted) showAdminSnack(context, 'No email app found. Write to $email');
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Manage', title: 'Support'),
      FilterBar(children: [
        for (final (value, label) in [('', 'All topics'), ..._topicLabels.entries.map((e) => (e.key, e.value))])
          ChoiceChip(
            label: Text(label),
            selected: _topic == value,
            showCheckmark: false,
            selectedColor: ForgeColors.ink,
            backgroundColor: ForgeColors.paper,
            side: BorderSide(color: _topic == value ? ForgeColors.ink : ForgeColors.line),
            labelStyle: ForgeType.ui(
                fontSize: 13, fontWeight: FontWeight.w600, color: _topic == value ? ForgeColors.forgeCream : ForgeColors.ink),
            onSelected: (_) {
              setState(() => _topic = value);
              reload();
            },
          ),
        FilterDropdown(
          value: _resolved,
          options: const [('false', 'Open'), ('true', 'Resolved'), ('', 'Open or resolved')],
          onChanged: (v) {
            setState(() => _resolved = v);
            reload();
          },
        ),
      ]),
      TableDetailLayout(
        table: listOr(AdminTable<Json>(
          rows: items,
          idOf: (m) => '${m['_id']}',
          page: page,
          total: total,
          limit: limit,
          onPage: (p) => reload(toPage: p),
          selected: _selected?['_id']?.toString(),
          onSelect: (m) => setState(() => _selected = m),
          emptyText: 'No messages match these filters.',
          columns: [
            AdminColumn('Topic', width: 110, (m) => Text(topicLabel(m['topic']))),
            AdminColumn('Message', flex: 5,
                (m) => Text('${m['message'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis)),
            AdminColumn(
                'User', flex: 2, (m) => Text(ownerName(m['userId']), maxLines: 1, overflow: TextOverflow.ellipsis)),
            AdminColumn('Date', width: 104, (m) => Text(fmtDate(m['createdAt']))),
            AdminColumn('Status', width: 104, (m) {
              return m['resolvedAt'] == null
                  ? const StateChip('Open', ChipTone.warning)
                  : const StateChip('Resolved', ChipTone.neutral);
            }),
          ],
        )),
        detail: _selected == null ? null : _detailPanel(_selected!),
        placeholder: 'Select a message to read it in full.',
      ),
    ]);
  }

  Widget _detailPanel(Json m) {
    final owner = m['userId'];
    final resolved = m['resolvedAt'] != null;
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        eyebrowText(topicLabel(m['topic'])),
        const SizedBox(height: 10),
        SelectableText(
          '${m['message'] ?? ''}',
          style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.ink, height: 1.5),
        ),
        const SizedBox(height: 16),
        DetailLine('From', owner is Map ? '${owner['name'] ?? ''} · ${owner['email'] ?? ''}' : 'Deleted user'),
        DetailLine('Sent', fmtDate(m['createdAt'], pattern: 'd MMM yyyy, h:mm a')),
        DetailLine('Emailed', m['emailed'] == true ? 'Yes, to support inbox' : 'No, email failed: only here'),
        DetailLine('Resolved', resolved ? fmtDate(m['resolvedAt']) : 'Not yet'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (owner is Map)
            PillButton(label: 'Reply by email', style: PillStyle.outline, onPressed: () => _reply(m)),
          PillButton(
            label: resolved ? 'Reopen' : 'Mark resolved',
            style: resolved ? PillStyle.outline : PillStyle.primary,
            busy: _busy,
            onPressed: () => _setResolved(!resolved),
          ),
        ]),
      ]),
    );
  }
}
