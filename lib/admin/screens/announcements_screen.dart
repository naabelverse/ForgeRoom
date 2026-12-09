import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

const _types = [('app_update', 'App update'), ('recommendation', 'Recommendation')];
String typeLabel(Object? type) => type == 'recommendation' ? 'Recommendation' : 'App update';

/// Announcements: every one (active or not), with a create/edit form in the
/// detail panel. The mobile app keeps reading GET /api/announcements.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key, this.startNew = false});

  /// Open with the "New announcement" form already showing.
  final bool startNew;

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> with PagedList<AnnouncementsScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _type = 'app_update';
  bool _active = true;

  /// null: no form; {}: a new announcement; otherwise the row being edited.
  Json? _editing;
  String? _formError;
  bool _busy = false;

  @override
  String get listPath => '/api/admin/announcements';

  @override
  void initState() {
    super.initState();
    if (widget.startNew) _editing = const {};
    reload();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _open(Json row) => setState(() {
        _editing = row;
        _formError = null;
        _title.text = '${row['title'] ?? ''}';
        _body.text = '${row['body'] ?? ''}';
        _type = row['type'] == 'recommendation' ? 'recommendation' : 'app_update';
        _active = row['active'] as bool? ?? true;
      });

  Future<void> _save() async {
    final title = _title.text.trim();
    final body = _body.text.trim();
    final error = title.isEmpty
        ? 'Add a title.'
        : body.isEmpty
            ? 'Add a message.'
            : null;
    setState(() => _formError = error);
    if (error != null) return;
    final fields = {'type': _type, 'title': title, 'body': body, 'active': _active};
    final id = _editing?['_id'];
    setState(() => _busy = true);
    try {
      if (id == null) {
        await api.post('/api/admin/announcements', fields);
      } else {
        await api.patch('/api/admin/announcements/$id', fields);
      }
      if (!mounted) return;
      showAdminSnack(context, id == null ? 'Announcement published.' : 'Changes saved.');
      setState(() => _editing = null);
      await reload(toPage: id == null ? 1 : page);
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final row = _editing!;
    final ok = await confirmDestructive(
      context,
      title: 'Delete this announcement?',
      body: '“${row['title']}” disappears from the app for everyone. To hide it but keep it, switch it off instead.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await api.delete('/api/admin/announcements/${row['_id']}');
      removeItem(row['_id']);
      if (mounted) setState(() => _editing = null);
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(children: [
      AdminPageHeader(eyebrow: 'Manage', title: 'Announcements', actions: [
        PillButton(label: 'New announcement', icon: Icons.add, onPressed: () => _open(const {})),
      ]),
      TableDetailLayout(
        table: listOr(AdminTable<Json>(
          rows: items,
          idOf: (a) => '${a['_id']}',
          page: page,
          total: total,
          limit: limit,
          onPage: (p) => reload(toPage: p),
          selected: _editing?['_id']?.toString(),
          onSelect: _open,
          emptyText: 'No announcements yet. Publish one to reach every app user.',
          columns: [
            AdminColumn('Title', flex: 5, (a) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${a['title']}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${a['body']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
              ]);
            }),
            AdminColumn('Type', width: 130, (a) => Text(typeLabel(a['type']))),
            AdminColumn('Status', width: 90, (a) {
              return a['active'] == false
                  ? const StateChip('Off', ChipTone.neutral)
                  : const StateChip('Live', ChipTone.ok);
            }),
            AdminColumn('Created', width: 110, (a) => Text(fmtDate(a['createdAt']))),
          ],
        )),
        detail: _editing == null ? null : _form(),
        placeholder: 'Select an announcement to edit it, or create a new one.',
      ),
    ]);
  }

  Widget _form() {
    final isNew = _editing!['_id'] == null;
    return AdminCard(
      title: isNew ? 'New announcement' : 'Edit announcement',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        eyebrowText('Type'),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          for (final (value, label) in _types)
            ChoiceChip(
              label: Text(label),
              selected: _type == value,
              showCheckmark: false,
              selectedColor: ForgeColors.clayTint,
              backgroundColor: ForgeColors.paper,
              side: BorderSide(color: _type == value ? ForgeColors.clay : ForgeColors.line),
              labelStyle: ForgeType.ui(fontSize: 13, fontWeight: FontWeight.w600, color: ForgeColors.ink),
              onSelected: (_) => setState(() => _type = value),
            ),
        ]),
        const SizedBox(height: 16),
        AdminField(key: const Key('announcement-title'), controller: _title, label: 'Title', maxLength: 120),
        const SizedBox(height: 8),
        AdminField(
            key: const Key('announcement-body'), controller: _body, label: 'Message', maxLines: 5, maxLength: 1000),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _active,
          activeThumbColor: ForgeColors.forgeCream,
          activeTrackColor: ForgeColors.olive,
          title: Text('Show in the app', style: ForgeType.ui(fontSize: 14, color: ForgeColors.ink)),
          subtitle: Text(_active ? 'Live for everyone' : 'Hidden, kept for later',
              style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
          onChanged: (v) => setState(() => _active = v),
        ),
        if (_formError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_formError!, style: ForgeType.ui(fontSize: 13, color: AdminTones.criticalFg)),
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          PillButton(label: isNew ? 'Publish' : 'Save changes', busy: _busy, onPressed: _save),
          PillButton(label: 'Cancel', style: PillStyle.outline, onPressed: () => setState(() => _editing = null)),
          if (!isNew) PillButton(label: 'Delete', style: PillStyle.danger, onPressed: _busy ? null : _delete),
        ]),
      ]),
    );
  }
}
