import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../admin_session.dart';
import '../widgets/admin_shell.dart';
import 'app_activity_screen.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

String signInMethod(Json u) => '${u['googleId'] ?? ''}'.isEmpty ? 'Email' : 'Google';

bool isPro(Json u) {
  final until = DateTime.tryParse('${u['proUntil']}');
  return until != null && until.isAfter(DateTime.now());
}

String planText(Json u) => u['role'] == 'admin'
    ? 'Admin'
    : isPro(u)
        ? 'Pro until ${fmtDate(u['proUntil'], pattern: 'd MMM')}'
        : 'Free';

Widget statusChip(Json u) => u['status'] == 'suspended'
    ? const StateChip('Suspended', ChipTone.critical)
    : const StateChip('Active', ChipTone.ok);

/// True when the user was last active 14 or more days before [now]; false when never recorded.
bool isQuiet(Json u, DateTime now) {
  final d = DateTime.tryParse('${u['lastActiveAt']}');
  return d != null && now.difference(d).inDays >= 14;
}

/// Users: search + filters, table, and a detail panel with account actions.
class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key, this.focusUserId, this.onSeeActivity});

  /// Opens this user's panel on load (from the App activity screen).
  final String? focusUserId;
  final void Function(String id, String name)? onSeeActivity;

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> with PagedList<UsersScreen> {
  final _q = TextEditingController();
  Timer? _debounce;
  String _provider = '';
  String _status = '';
  String _plan = '';
  String? _sortKey;
  bool _asc = true;
  Json? _selected;
  Json? _detail;
  bool _busy = false;

  @override
  String get listPath => '/api/admin/users';

  @override
  Map<String, String> get listQuery => {
        'q': _q.text.trim(),
        'provider': _provider,
        'status': _status,
        'plan': _plan,
        // Last active sorts on the server (across every page); other columns sort the loaded page.
        if (_sortKey == 'lastActive') 'sort': _asc ? 'lastActive' : '-lastActive',
      };

  @override
  void initState() {
    super.initState();
    reload();
    if (widget.focusUserId != null) _focus(widget.focusUserId!);
  }

  /// Selects a user by id once their detail has arrived, so the panel never shows a null name.
  Future<void> _focus(String id) async {
    try {
      final detail = await api.get('/api/admin/users/$id');
      // An admin row click while this loads wins, like _select's guard.
      if (!mounted || (_selected != null && _selected!['_id'] != id)) return;
      setState(() {
        _selected = (detail['user'] as Map).cast<String, dynamic>();
        _detail = detail;
      });
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _search(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => reload());
  }

  void _sort(String key) {
    final wasServer = _sortKey == 'lastActive';
    setState(() {
      _asc = _sortKey == key ? !_asc : true;
      _sortKey = key;
    });
    if (key == 'lastActive' || wasServer) reload();
  }

  Future<void> _select(Json row) async {
    setState(() {
      _selected = row;
      _detail = null;
    });
    try {
      final detail = await api.get('/api/admin/users/${row['_id']}');
      if (mounted && _selected?['_id'] == row['_id']) setState(() => _detail = detail);
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    }
  }

  Future<void> _update(Json body) async {
    final id = _selected!['_id'];
    setState(() => _busy = true);
    try {
      final res = await api.patch('/api/admin/users/$id', body);
      final user = (res['user'] as Map).cast<String, dynamic>();
      replaceItem(user);
      if (mounted) setState(() => _selected = {..._selected!, ...user});
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _suspend(String name) async {
    final ok = await confirmDestructive(
      context,
      title: 'Suspend $name?',
      body: "They're signed out right away and can't sign in until you reactivate the account.",
      confirmLabel: 'Suspend',
    );
    if (ok) await _update({'status': 'suspended'});
  }

  Future<void> _demote(String name) async {
    final ok = await confirmDestructive(
      context,
      title: 'Remove admin access?',
      body: '$name will no longer be able to open the admin console.',
      confirmLabel: 'Remove admin',
    );
    if (ok) await _update({'role': 'user'});
  }

  Future<void> _delete(String name) async {
    final count = _selected?['designCount'] ?? 0;
    final ok = await confirmDestructive(
      context,
      title: 'Delete $name?',
      body: 'This deletes the account with its $count designs, images and feedback. It can’t be undone.',
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    final id = _selected!['_id'];
    setState(() => _busy = true);
    try {
      await api.delete('/api/admin/users/$id');
      removeItem(id);
      if (mounted) setState(() => _selected = null);
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pro(bool grant) async {
    final ok = await confirmDestructive(
      context,
      title: grant ? 'Grant 30 days Pro?' : 'End Pro?',
      body: !grant
          ? 'They go back to the free plan right away.'
          : isPro(_selected!)
              ? 'A new 30-day pass starts today, with no payment. Their unused designs carry over.'
              : 'They get Pro for 30 days with no payment.',
      confirmLabel: grant ? 'Grant' : 'End Pro',
      destructive: !grant,
    );
    if (!ok || !mounted) return;
    final row = _selected!;
    setState(() => _busy = true);
    try {
      final path = '/api/admin/users/${row['_id']}/pro';
      if (grant) {
        await api.post(path, {});
      } else {
        await api.delete(path);
      }
      final detail = await api.get('/api/admin/users/${row['_id']}');
      if (!mounted) return;
      final user = (detail['user'] as Map).cast<String, dynamic>();
      replaceItem(user);
      setState(() {
        _detail = detail;
        _selected = {...row, ...user};
      });
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _bonusReasons = ['Bad render result', 'Bug on our side', 'Support goodwill', 'Testing'];

  /// "Give 1 design": asks for a reason (kept in the Activity log), then adds
  /// one design until the user's current month or Pro pass ends.
  Future<void> _giveDesign(String name) async {
    final billing = (_detail?['billing'] as Map?)?.cast<String, dynamic>();
    final until =
        billing?['resetsAt'] == null ? 'the end of their current month or pass' : fmtDate(billing!['resetsAt']);
    var reason = _bonusReasons.first;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeColors.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Give $name 1 more design?', style: ForgeType.display(fontSize: 22, color: ForgeColors.ink)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: StatefulBuilder(
            builder: (ctx, setInner) =>
                Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('It lasts until $until.', style: ForgeType.ui(fontSize: 14, color: ForgeColors.ink, height: 1.45)),
              const SizedBox(height: 16),
              eyebrowText('Reason'),
              const SizedBox(height: 8),
              FilterDropdown(
                value: reason,
                options: [for (final r in _bonusReasons) (r, r)],
                onChanged: (v) => setInner(() => reason = v),
              ),
            ]),
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(foregroundColor: ForgeColors.ink, minimumSize: const Size(64, 44)),
            child: const Text('Cancel'),
          ),
          PillButton(label: 'Give design', onPressed: () => Navigator.of(ctx).pop(true)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final id = _selected!['_id'];
    setState(() => _busy = true);
    try {
      final res = await api.post('/api/admin/users/$id/bonus', {'reason': reason});
      if (mounted && _selected?['_id'] == id) {
        setState(() => _detail = {...?_detail, 'billing': res['billing']});
        showAdminSnack(context, 'Gave $name 1 extra design.');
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
      const AdminPageHeader(eyebrow: 'Manage', title: 'Users', actions: [ExportButton('users')]),
      FilterBar(children: [
        SizedBox(
          width: 280,
          child: AdminField(
            controller: _q,
            label: 'Search',
            hint: 'Name or email',
            prefixIcon: Icons.search,
            onChanged: _search,
          ),
        ),
        FilterDropdown(
          value: _provider,
          options: const [('', 'All sign-in methods'), ('email', 'Email'), ('google', 'Google')],
          onChanged: (v) {
            setState(() => _provider = v);
            reload();
          },
        ),
        FilterDropdown(
          value: _status,
          options: const [('', 'All statuses'), ('active', 'Active'), ('suspended', 'Suspended')],
          onChanged: (v) {
            setState(() => _status = v);
            reload();
          },
        ),
        FilterDropdown(
          value: _plan,
          options: const [('', 'All plans'), ('free', 'Free'), ('pro', 'Pro'), ('admin', 'Admin')],
          onChanged: (v) {
            setState(() => _plan = v);
            reload();
          },
        ),
      ]),
      TableDetailLayout(
        table: listOr(AdminTable<Json>(
          rows: items,
          idOf: (u) => '${u['_id']}',
          page: page,
          total: total,
          limit: limit,
          onPage: (p) => reload(toPage: p),
          sortKey: _sortKey,
          sortAscending: _asc,
          onSort: _sort,
          selected: _selected == null ? null : '${_selected!['_id']}',
          onSelect: _select,
          emptyText: 'No users match these filters.',
          columns: [
            AdminColumn('Name', key: 'name', flex: 4, sortValue: (u) => '${u['name']}'.toLowerCase(), (u) {
              return Row(children: [
                UserAvatar('${u['name']}', url: u['avatarUrl'] as String?),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Tooltip(
                      message: '${u['name']}',
                      child: Text('${u['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    Text('${u['email']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
                  ]),
                ),
              ]);
            }),
            AdminColumn(
                'Designs',
                key: 'designs',
                width: 96, // ~14 px clear of Name and Joined
                sortValue: (u) => (u['designCount'] as num?) ?? 0,
                (u) => Text('${u['designCount'] ?? 0}')),
            AdminColumn(
                'Joined',
                key: 'joined',
                width: 96,
                sortValue: (u) => '${u['createdAt']}',
                (u) => Text(fmtDate(u['createdAt']))),
            AdminColumn(
                'Last active',
                key: 'lastActive',
                width: 146, // LAST ACTIVE plus the sort arrow
                (u) => Text.rich(TextSpan(children: [
                      TextSpan(text: u['lastActiveAt'] == null ? '—' : timeAgo(u['lastActiveAt'], DateTime.now())),
                      if (isQuiet(u, DateTime.now()))
                        TextSpan(text: ' quiet', style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
                    ]))),
            // No Role or Sign-in column: Plan reads "Admin", the filter and detail panel show sign-in,
            // and Name needs the room.
            AdminColumn('Plan', width: 108, (u) => Text(planText(u))),
            const AdminColumn('Status', width: 88, statusChip),
          ],
        )),
        detail: _selected == null ? null : _detailPanel(_selected!),
        placeholder: 'Select a user to see their profile and actions.',
      ),
    ]);
  }

  Widget _detailPanel(Json u) {
    final name = '${u['name']}';
    final self = context.watch<AdminSession>().user?.id == u['_id'];
    final suspended = u['status'] == 'suspended';
    final admin = u['role'] == 'admin';
    final designs = (_detail?['designs'] as List? ?? const []).cast<Json>();
    final feedback = (_detail?['feedback'] as List? ?? const []).cast<Json>();
    final payments = (_detail?['payments'] as List? ?? const []).cast<Json>();
    final activity = (_detail?['recentActivity'] as List? ?? const []).cast<Json>();
    final billing = (_detail?['billing'] as Map?)?.cast<String, dynamic>();
    final muted = ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft);
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          UserAvatar(name, url: u['avatarUrl'] as String?, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: ForgeType.display(fontSize: 20, color: ForgeColors.ink)),
              Text('${u['email']}', style: muted),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 6, children: [statusChip(u), if (admin) const StateChip('Admin', ChipTone.neutral)]),
        const SizedBox(height: 16),
        DetailLine('Sign-in method', signInMethod(u)),
        DetailLine('Joined', fmtDate(u['createdAt'])),
        DetailLine(
            'Last active', u['lastActiveAt'] == null ? 'Not recorded yet' : timeAgo(u['lastActiveAt'], DateTime.now())),
        DetailLine('Platform · app version',
            '${u['lastPlatform'] ?? ''}'.isEmpty ? '—' : platformText(u['lastPlatform'], u['lastAppVersion'])),
        if (_detail != null) DetailLine('Wrong passwords · 30 days', '${_detail!['failedLogins30d'] ?? 0}'),
        DetailLine('Designs', '${u['designCount'] ?? designs.length}'),
        DetailLine('Plan', planText(u)),
        if (billing != null && billing['quota'] != null)
          DetailLine(
              'Usage this window',
              '${billing['used']} of ${billing['quota']}'
                  '${(billing['bonus'] as num? ?? 0) > 0 ? ' (incl. ${billing['bonus']} extra)' : ''}'),
        const Divider(height: 24, color: ForgeColors.line),
        if (self)
          Text('This is your account. Another admin has to change it.', style: muted)
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            suspended
                ? PillButton(
                    label: 'Reactivate account',
                    style: PillStyle.outline,
                    busy: _busy,
                    onPressed: () => _update({'status': 'active'}))
                : PillButton(
                    label: 'Suspend account', style: PillStyle.outline, busy: _busy, onPressed: () => _suspend(name)),
            admin
                ? PillButton(
                    label: 'Remove admin', style: PillStyle.outline, onPressed: _busy ? null : () => _demote(name))
                : PillButton(
                    label: 'Make admin',
                    style: PillStyle.outline,
                    onPressed: _busy ? null : () => _update({'role': 'admin'})),
            if (!admin)
              PillButton(
                  label: 'Give 1 design',
                  style: PillStyle.outline,
                  onPressed: _busy || _detail == null ? null : () => _giveDesign(name)),
            if (!admin)
              PillButton(
                  label: 'Grant 30 days Pro', style: PillStyle.outline, onPressed: _busy ? null : () => _pro(true)),
            if (!admin && isPro(u))
              PillButton(label: 'End Pro', style: PillStyle.outline, onPressed: _busy ? null : () => _pro(false)),
            PillButton(label: 'Delete account', style: PillStyle.danger, onPressed: _busy ? null : () => _delete(name)),
          ]),
        const Divider(height: 32, color: ForgeColors.line),
        eyebrowText('Their designs'),
        const SizedBox(height: 8),
        if (_detail == null)
          const LoadingPanel()
        else if (designs.isEmpty)
          Text('No designs yet.', style: muted)
        else
          for (final d in designs.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                PaletteStrip(paletteColors(d['colorPalette']), width: 64, height: 14),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${d['title'] ?? 'Untitled'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink)),
                ),
                Text(fmtDate(d['createdAt'], pattern: 'd MMM'),
                    style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
              ]),
            ),
        if (_detail != null) ...[
          const SizedBox(height: 16),
          eyebrowText('Recent activity'),
          const SizedBox(height: 8),
          if (activity.isEmpty)
            Text('No app activity yet.', style: muted)
          else
            for (final e in activity.take(10))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(
                    child: Text('${timeAgo(e['createdAt'], DateTime.now())} · ${eventText(e)}',
                        style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink)),
                  ),
                  const SizedBox(width: 8),
                  StateChip(eventKind('${e['type']}').$1, eventKind('${e['type']}').$2),
                ]),
              ),
          TextButton(
            onPressed: widget.onSeeActivity == null ? null : () => widget.onSeeActivity!('${u['_id']}', name),
            child: const Text('See all activity →'),
          ),
          const SizedBox(height: 16),
          eyebrowText('Their payments'),
          const SizedBox(height: 8),
          if (payments.isEmpty)
            Text('No payments.', style: muted)
          else
            for (final p in payments)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                    '${p['orderNumber']}  RM${p['amount']}  ${p['status']}  ${fmtDate(p['createdAt'], pattern: 'd MMM')}',
                    style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink)),
              ),
          const SizedBox(height: 16),
          eyebrowText('Their feedback'),
          const SizedBox(height: 8),
          if (feedback.isEmpty)
            Text('No feedback.', style: muted)
          else
            for (final f in feedback.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text('${'★' * ((f['rating'] as num?)?.toInt() ?? 0)}  ${f['comment'] ?? ''}',
                    style: ForgeType.ui(fontSize: 13, color: ForgeColors.ink)),
              ),
        ],
      ]),
    );
  }
}
