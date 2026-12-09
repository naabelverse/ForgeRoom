import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// Every audit action the backend writes, with a readable label.
const auditActions = {
  'user.suspend': 'Suspended a user',
  'user.reactivate': 'Reactivated a user',
  'user.promote': 'Made an admin',
  'user.demote': 'Removed an admin',
  'user.delete': 'Deleted a user',
  'user.grant_pro': 'Granted Pro',
  'user.end_pro': 'Ended Pro',
  'user.bonus': 'Gave an extra design',
  'payment.recheck': 'Checked a payment with Bayarcash',
  'payment.refund': 'Marked a payment refunded',
  'support.resolve': 'Resolved a support message',
  'support.reply': 'Replied to a support message',
  'settings.update': 'Changed app settings',
  'settings.test_alert': 'Sent a test alert email',
  'settings.pay_tester_add': 'Added a payment tester',
  'settings.pay_tester_remove': 'Removed a payment tester',
  'design.delete': 'Deleted a design',
  'ikea.clear': 'Cleared a saved IKEA search',
  'ikea.clear_all': 'Cleared all saved IKEA searches',
  'announcement.create': 'Published an announcement',
  'announcement.update': 'Edited an announcement',
  'announcement.delete': 'Deleted an announcement',
  'feedback.review': 'Reviewed feedback',
  'style.hide': 'Hid style',
  'style.show': 'Showed style',
};

/// Activity log: who did what, filterable by admin and action.
class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key});

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> with PagedList<ActivityScreen> {
  String _admin = '';
  String _action = '';
  List<(String, String)> _admins = const [];

  @override
  String get listPath => '/api/admin/audit';

  @override
  Map<String, String> get listQuery => {'adminId': _admin, 'action': _action};

  @override
  void initState() {
    super.initState();
    reload();
    _loadAdmins();
  }

  Future<void> _loadAdmins() async {
    try {
      final res = await api.get('/api/admin/users', {'role': 'admin', 'limit': '100'});
      if (!mounted) return;
      setState(() => _admins = [
            for (final u in (res['items'] as List? ?? const []).cast<Map>()) ('${u['_id']}', '${u['name']}'),
          ]);
    } on AdminApiException {
      // The filter just stays at "All admins".
    }
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Security', title: 'Activity log'),
      FilterBar(children: [
        FilterDropdown(
          value: _admin,
          options: [('', 'All admins'), ..._admins],
          onChanged: (v) {
            setState(() => _admin = v);
            reload();
          },
        ),
        FilterDropdown(
          value: _action,
          options: [('', 'All actions'), for (final e in auditActions.entries) (e.key, e.value)],
          onChanged: (v) {
            setState(() => _action = v);
            reload();
          },
        ),
      ]),
      listOr(AdminTable<Json>(
        rows: items,
        idOf: (a) => '${a['_id']}',
        page: page,
        total: total,
        limit: limit,
        onPage: (p) => reload(toPage: p),
        emptyText: 'No admin actions recorded yet.',
        columns: [
          AdminColumn('When', width: 160, (a) => Text(fmtDate(a['createdAt'], pattern: 'd MMM yyyy, h:mm a'))),
          AdminColumn(
              'Admin', flex: 2, (a) => Text(ownerName(a['adminId']), maxLines: 1, overflow: TextOverflow.ellipsis)),
          AdminColumn('Action', flex: 3, (a) => Text(auditActions[a['action']] ?? '${a['action']}')),
          AdminColumn('Details', flex: 5, (a) {
            return Text('${a['summary'] ?? ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft));
          }),
        ],
      )),
    ]);
  }
}
