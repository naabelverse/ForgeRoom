import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../services/design_pdf.dart' show DesignPdfFonts;
import '../admin_api.dart';
import '../download_stub.dart' if (dart.library.js_interop) '../download_web.dart';
import '../report_pdf.dart';
import 'admin_table.dart' show showAdminSnack;
import 'admin_widgets.dart';

/// Pick a month, then download its report PDF.
Future<void> showReportDialog(BuildContext context, {DateTime? now}) => showDialog<void>(
      context: context,
      builder: (_) => _ReportDialog(months: reportMonths(now ?? DateTime.now()), api: context.read<AdminApi>()),
    );

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.months, required this.api});
  final List<String> months;
  final AdminApi api;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  late String _month = widget.months.first;
  bool _busy = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    try {
      final report = await widget.api.get('/api/admin/report', {'month': _month});
      final bytes = await buildReportPdf(report, fonts: await DesignPdfFonts.load());
      downloadBytes(reportFileName(_month), bytes, mime: 'application/pdf');
      if (mounted) Navigator.of(context).pop();
    } on AdminApiException catch (e) {
      if (mounted) showAdminSnack(context, e.message);
    } catch (e, st) {
      debugPrint('report failed: $e\n$st');
      if (mounted) showAdminSnack(context, 'Could not make the report. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Monthly report'),
        content: DropdownButton<String>(
          value: _month,
          isExpanded: true,
          items: [
            for (final m in widget.months)
              DropdownMenuItem(value: m, child: Text(DateFormat('MMMM yyyy').format(DateTime.parse('$m-01')))),
          ],
          onChanged: _busy ? null : (m) => setState(() => _month = m!),
        ),
        actions: [
          TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
          PillButton(label: 'Download', busy: _busy, onPressed: _busy ? null : _download),
        ],
      );
}
