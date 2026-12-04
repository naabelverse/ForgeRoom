import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// Payments: every Bayarcash order, filterable by status.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> with PagedList<PaymentsScreen> {
  String _status = '';

  @override
  String get listPath => '/api/admin/payments';

  @override
  Map<String, String> get listQuery => {'status': _status};

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Widget build(BuildContext context) {
    // Null until the list has loaded, so the headline never shows a false RM0.
    final revenue = listBody['revenueThisMonth'];
    return AdminPage(children: [
      const AdminPageHeader(eyebrow: 'Manage', title: 'Payments'),
      FilterBar(children: [
        FilterDropdown(
          value: _status,
          options: const [
            ('', 'All'),
            ('paid', 'paid'),
            ('pending', 'pending'),
            ('failed', 'failed'),
            ('cancelled', 'cancelled'),
          ],
          onChanged: (v) {
            setState(() => _status = v);
            reload();
          },
        ),
        if (revenue != null)
          Text('RM$revenue paid this month', style: ForgeType.display(fontSize: 18, color: ForgeColors.ink)),
      ]),
      listOr(AdminTable<Map<String, dynamic>>(
        rows: items,
        idOf: (p) => '${p['orderNumber']}',
        page: page,
        total: total,
        limit: limit,
        onPage: (p) => reload(toPage: p),
        emptyText: 'No payments match this filter.',
        columns: [
          AdminColumn('Date', width: 100, (p) => Text(fmtDate(p['createdAt']))),
          AdminColumn('User', flex: 3, (p) {
            return Text(ownerName(p['userId']), maxLines: 1, overflow: TextOverflow.ellipsis);
          }),
          AdminColumn('Amount', width: 80, (p) => Text('RM${p['amount']}')),
          AdminColumn(
              'Status',
              width: 140,
              (p) => Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
                    Text('${p['status']}'),
                    if (p['abandoned'] == true) const StateChip('Abandoned', ChipTone.warning),
                  ])),
          AdminColumn('Source', width: 84, (p) => Text('${p['source'] ?? '—'}')),
          // One line each at 1024 px (was "FR2026120 / 3001"). Order is wide enough for a whole
          // FR number; a long admin-grant id ("AD" + 24) ends in "…" with the full text in the tooltip.
          AdminColumn('Bank', flex: 2, (p) => _oneLine('${p['payerBankName'] ?? '—'}')),
          AdminColumn('Order', width: 130, (p) => _oneLine('${p['orderNumber']}')),
        ],
      )),
    ]);
  }
}

/// One line with "…", the whole value on hover.
Widget _oneLine(String s) => Tooltip(message: s, child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis));
