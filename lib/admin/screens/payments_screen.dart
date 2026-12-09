import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../admin_api.dart';
import '../widgets/admin_shell.dart';
import '../widgets/admin_table.dart';
import '../widgets/admin_widgets.dart';

/// Payments: every Bayarcash order, filterable by status, with a detail panel
/// to re-check an FPX order with Bayarcash or record a refund.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> with PagedList<PaymentsScreen> {
  String _status = '';
  Json? _selected;
  String? _busy; // 'recheck' or 'refund' while it runs

  @override
  String get listPath => '/api/admin/payments';

  @override
  Map<String, String> get listQuery => {'status': _status};

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> _act(String action) async {
    final p = _selected!;
    if (action == 'refund') {
      final ok = await confirmDestructive(
        context,
        title: 'Mark as refunded?',
        body: 'Send RM${p['amount']} back to ${ownerName(p['userId'])} first, from the Bayarcash console or by bank '
            "transfer. This only records the refund: the payment leaves this month's revenue and its Pro pass ends now.",
        confirmLabel: 'Mark refunded',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = action);
    try {
      final res = await api.post('/api/admin/payments/${p['_id']}/$action', {});
      final updated = Map<String, dynamic>.from(res['payment'] as Map);
      replaceItem(updated);
      if (mounted) {
        setState(() => _selected = updated);
        showAdminSnack(context, '${res['result'] ?? 'Marked as refunded.'}');
      }
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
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
            ('refunded', 'refunded'),
          ],
          onChanged: (v) {
            setState(() => _status = v);
            reload();
          },
        ),
        if (revenue != null)
          Text('RM$revenue paid this month', style: ForgeType.display(fontSize: 18, color: ForgeColors.ink)),
      ]),
      TableDetailLayout(
        table: listOr(AdminTable<Map<String, dynamic>>(
          rows: items,
          idOf: (p) => '${p['orderNumber']}',
          page: page,
          total: total,
          limit: limit,
          onPage: (p) => reload(toPage: p),
          selected: _selected?['orderNumber']?.toString(),
          onSelect: (p) => setState(() => _selected = p),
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
        detail: _selected == null ? null : _detailPanel(_selected!),
        placeholder: 'Select a payment to see it in full.',
      ),
    ]);
  }

  Widget _detailPanel(Json p) {
    final owner = p['userId'];
    final fpx = p['source'] == 'fpx';
    final start = p['periodStart'], end = p['periodEnd'];
    return AdminCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('RM${p['amount']} · ${p['status']}', style: ForgeType.display(fontSize: 22, color: ForgeColors.ink)),
        const SizedBox(height: 12),
        DetailLine('User', owner is Map ? '${owner['name'] ?? ''} · ${owner['email'] ?? ''}' : ownerName(owner)),
        DetailLine('Order', '${p['orderNumber']}'),
        DetailLine('Paid via', _paidVia(p)),
        if (p['transactionId'] != null) DetailLine('Transaction', '${p['transactionId']}'),
        if (p['exchangeReference'] != null) DetailLine('FPX reference', '${p['exchangeReference']}'),
        DetailLine('Created', fmtDate(p['createdAt'], pattern: 'd MMM yyyy, h:mm a')),
        if (start != null && end != null) DetailLine('Pass', '${fmtDate(start)} – ${fmtDate(end)}'),
        if (p['refundedAt'] != null)
          DetailLine(
              'Refunded', '${fmtDate(p['refundedAt'])}${p['refundedBy'] == null ? ' (reported by Bayarcash)' : ''}'),
        if (fpx) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: [
            PillButton(
              label: 'Check with Bayarcash',
              style: PillStyle.outline,
              busy: _busy == 'recheck',
              onPressed: _busy == null ? () => _act('recheck') : null,
            ),
            if (p['status'] == 'paid')
              PillButton(
                label: 'Mark as refunded',
                style: PillStyle.danger,
                busy: _busy == 'refund',
                onPressed: _busy == null ? () => _act('refund') : null,
              ),
          ]),
        ] else
          Text('Admin grants have no Bayarcash order. Use End Pro on the user instead.',
              style: ForgeType.ui(fontSize: 13, color: ForgeColors.inkSoft)),
      ]),
    );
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
