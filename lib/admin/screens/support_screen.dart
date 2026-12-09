import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

const _topicLabels = {'design': 'My design', 'bug': 'Bug', 'idea': 'Suggestion', 'payment': 'Payment'};

String topicLabel(Object? topic) => _topicLabels[topic] ?? '$topic';

/// Support: messages sent from the app's Help & support sheet, with topic and
/// status filters, and a detail panel to reply (emailed to the user and kept
/// as a thread) and mark resolved.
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
  final _replyText = TextEditingController();

  @override
  String get listPath => '/api/admin/support';

  @override
  Map<String, String> get listQuery => {'topic': _topic, 'resolved': _resolved};

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    _replyText.dispose();
    super.dispose();
  }

  void _select(Json m) {
    if (m['_id'] != _selected?['_id']) _replyText.clear();
    setState(() => _selected = m);
  }

  Future<void> _setResolved(bool resolved) async {
    if (_busy) return;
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

  Future<void> _reply({required bool resolve}) async {
    // A double click lands before the rebuild that disables the button: one reply only.
    if (_busy) return;
    final text = _replyText.text.trim();
    if (text.isEmpty) return showAdminSnack(context, 'Write a reply first.');
    final id = _selected!['_id'];
    setState(() => _busy = true);
    try {
      final res = await api.post('/api/admin/support/$id/reply', {'text': text, 'resolve': resolve});
      final m = (res['message'] as Map).cast<String, dynamic>();
      final change = {'_id': id, 'replies': m['replies'], 'resolvedAt': m['resolvedAt']};
      replaceItem(change);
      _replyText.clear();
      if (mounted) {
        setState(() => _selected = {..._selected!, ...change});
        showAdminSnack(context, 'Reply emailed.');
      }
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Manage', title: 'Support', actions: [ExportButton('support')]),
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
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _topic == value ? ForgeColors.forgeCream : ForgeColors.ink),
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
          onSelect: _select,
          emptyText: 'No messages match these filters.',
          columns: [
            AdminColumn('Topic', width: 110, (m) => Text(topicLabel(m['topic']))),
            AdminColumn(
                'Message', flex: 5, (m) => Text('${m['message'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis)),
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
          semanticsLabel: '${m['message'] ?? ''}',
          style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.ink, height: 1.5),
        ),
        const SizedBox(height: 16),
        DetailLine('From', owner is Map ? '${owner['name'] ?? ''} · ${owner['email'] ?? ''}' : 'Deleted user'),
        DetailLine('Sent', fmtDate(m['createdAt'], pattern: 'd MMM yyyy, h:mm a')),
        DetailLine('Emailed', m['emailed'] == true ? 'Yes, to support inbox' : 'No, email failed: only here'),
        DetailLine('Resolved', resolved ? fmtDate(m['resolvedAt']) : 'Not yet'),
        for (final r in (m['replies'] as List? ?? const []).cast<Map>()) _ReplyBubble(r),
        if (owner is Map) ...[
          const SizedBox(height: 4),
          AdminField(controller: _replyText, label: 'Your reply', maxLines: 4, maxLength: 4000),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (!resolved)
              PillButton(label: 'Send and resolve', busy: _busy, onPressed: () => _reply(resolve: true)),
            PillButton(
              label: 'Send only',
              style: resolved ? PillStyle.primary : PillStyle.outline,
              onPressed: _busy ? null : () => _reply(resolve: false),
            ),
          ]),
          const SizedBox(height: 12),
        ],
        Wrap(spacing: 8, runSpacing: 8, children: [
          PillButton(
            label: resolved ? 'Reopen' : 'Mark resolved',
            style: PillStyle.outline,
            onPressed: _busy ? null : () => _setResolved(!resolved),
          ),
        ]),
      ]),
    );
  }
}

/// One reply sent from the console: who, when, and the text.
class _ReplyBubble extends StatelessWidget {
  const _ReplyBubble(this.r);
  final Map r;

  @override
  Widget build(BuildContext context) {
    final admin = r['adminId'];
    final who = admin is Map ? '${admin['name'] ?? 'an admin'}' : 'an admin';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: ForgeColors.clayTint, borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Replied by $who · ${fmtDate(r['sentAt'], pattern: 'd MMM, h:mm a')}',
            style: ForgeType.ui(fontSize: 12.5, fontWeight: FontWeight.w600, color: ForgeColors.ink)),
        const SizedBox(height: 4),
        SelectableText('${r['text'] ?? ''}',
            semanticsLabel: '${r['text'] ?? ''}',
            style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.ink, height: 1.45)),
      ]),
    );
  }
}
