import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../admin_session.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// Admins: the list, promote an existing account by email, demote.
class AdminsScreen extends StatefulWidget {
  const AdminsScreen({super.key});

  @override
  State<AdminsScreen> createState() => _AdminsScreenState();
}

class _AdminsScreenState extends State<AdminsScreen> with PagedList<AdminsScreen> {
  final _email = TextEditingController();
  String? _formError;
  bool _busy = false;

  @override
  String get listPath => '/api/admin/users';

  @override
  Map<String, String> get listQuery => const {'role': 'admin'};

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _promote() async {
    final email = _email.text.trim().toLowerCase();
    if (!email.contains('@')) {
      setState(() => _formError = 'Enter the email of an existing account.');
      return;
    }
    setState(() {
      _busy = true;
      _formError = null;
    });
    try {
      final res = await api.get('/api/admin/users', {'q': email});
      final match = (res['items'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .where((u) => '${u['email']}'.toLowerCase() == email)
          .firstOrNull;
      if (match == null) {
        setState(() => _formError = 'No account uses that email. They need to sign up in the app first.');
      } else if (match['role'] == 'admin') {
        setState(() => _formError = '${match['name']} is already an admin.');
      } else {
        await api.patch('/api/admin/users/${match['_id']}', {'role': 'admin'});
        _email.clear();
        if (mounted) showAdminSnack(context, '${match['name']} is now an admin.');
        await reload();
      }
    } on AdminApiException catch (e) {
      if (mounted) setState(() => _formError = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _demote(Json u) async {
    final ok = await confirmDestructive(
      context,
      title: 'Remove admin access?',
      body: '${u['name']} will no longer be able to open the admin console. Their app account stays as it is.',
      confirmLabel: 'Remove admin',
    );
    if (!ok || !mounted) return;
    try {
      await api.patch('/api/admin/users/${u['_id']}', {'role': 'user'});
      removeItem(u['_id']);
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AdminSession>().user?.id;
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Security', title: 'Admins'),
      AdminCard(
        title: 'Promote by email',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              'The account must already exist in the app and be registered '
              'with email and password. Google sign-in accounts can\'t sign in '
              'to the admin console.',
              style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
              width: 320,
              child: AdminField(
                controller: _email,
                label: 'Email',
                keyboardType: TextInputType.emailAddress,
                onSubmitted: (_) => _promote(),
              ),
            ),
            PillButton(label: 'Make admin', busy: _busy, onPressed: _promote),
          ]),
          if (_formError != null) ...[
            const SizedBox(height: 10),
            Text(_formError!, style: ForgeType.ui(fontSize: 13, color: AdminTones.criticalFg)),
          ],
        ]),
      ),
      const SizedBox(height: 20),
      listOr(AdminTable<Json>(
        rows: items,
        idOf: (u) => '${u['_id']}',
        page: page,
        total: total,
        limit: limit,
        onPage: (p) => reload(toPage: p),
        emptyText: 'No admins.',
        columns: [
          AdminColumn('Name', flex: 4, (u) {
            return Row(children: [
              UserAvatar('${u['name']}', url: u['avatarUrl'] as String?),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u['_id'] == me ? '${u['name']} (you)' : '${u['name']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${u['email']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ForgeType.ui(fontSize: 12, color: ForgeColors.inkSoft)),
                ]),
              ),
            ]);
          }),
          AdminColumn('Status', width: 100, (u) {
            return u['status'] == 'suspended'
                ? const StateChip('Suspended', ChipTone.critical)
                : const StateChip('Active', ChipTone.ok);
          }),
          AdminColumn('Joined', width: 120, (u) => Text(fmtDate(u['createdAt']))),
          AdminColumn('', width: 130, alignEnd: true, (u) {
            if (u['_id'] == me) return const SizedBox.shrink();
            return TextButton(
              onPressed: () => _demote(u),
              style: TextButton.styleFrom(foregroundColor: AdminTones.criticalFg, minimumSize: const Size(44, 44)),
              child: const Text('Remove admin'),
            );
          }),
        ],
      )),
    ]);
  }
}
