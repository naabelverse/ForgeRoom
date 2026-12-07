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
      const AdminPageHeader(eyebrow: 'Manage', title: 'Payments', actions: [ExportButton('payments')]),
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
          AdminColumn('User', flex: 2, (p) {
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
          // One line each at 1024 px. Paid via replaces a separate Source column so a bank name
          // fits; an order id ("FR"/"AD" + 24) ends in "…" with the full text in the tooltip.
          AdminColumn('Paid via', flex: 3, (p) => _oneLine(_paidVia(p))),
          AdminColumn('Order', width: 130, (p) => _oneLine('${p['orderNumber']}')),
        ],
      )),
    ]);
  }
}

/// The payer's bank once FPX reports it; otherwise how the pass came.
String _paidVia(Map<String, dynamic> p) {
  final bank = p['payerBankName'];
  if (bank is String && bank.isNotEmpty) return bank;
  return switch (p['source']) {
    'admin' => 'Admin grant',
    'fpx' => 'FPX',
    'direct_debit' => 'Direct debit',
    _ => '—',
  };
}

/// One line with "…", the whole value on hover.
Widget _oneLine(String s) => Tooltip(message: s, child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis));
