import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../services/design_pdf.dart' show DesignPdfFonts;

const _ink = PdfColors.black;
const _grey = PdfColors.grey600;
const _rule = PdfColors.grey400;

/// Signed whole-number change, as a percent (or points); '—' with no base.
String changeLabel(num? now, num? before, {bool points = false}) {
  if (now == null || before == null || before == 0) return '—';
  final v = (points ? now - before : (now - before) / before * 100).round();
  return '${v > 0 ? '+' : ''}$v${points ? ' pts' : '%'}';
}

/// [now]'s month and the 11 before it, as 'yyyy-MM', newest first.
List<String> reportMonths(DateTime now) =>
    [for (var i = 0; i < 12; i++) DateFormat('yyyy-MM').format(DateTime(now.year, now.month - i))];

String reportFileName(String month) => 'forgeroom-report-$month.pdf';

num? _n(Object? v) => v as num?;

Future<Uint8List> buildReportPdf(Map<String, dynamic> report, {required DesignPdfFonts fonts}) async {
  final month = DateTime.parse('${report['month']}-01');
  final monthName = DateFormat('MMMM yyyy').format(month);
  final prevName = DateFormat('MMMM yyyy').format(DateTime(month.year, month.month - 1));
  final cur = (report['current'] as Map).cast<String, dynamic>();
  final prev = (report['previous'] as Map).cast<String, dynamic>();
  final daily = (report['daily'] as List? ?? const []).cast<Map<String, dynamic>>();
  final ai = (report['ai'] as Map).cast<String, dynamic>();
  final calls = (ai['calls'] as Map).cast<String, dynamic>();
  final costs = (ai['cost'] as Map).cast<String, dynamic>();
  final rt = (report['ratings'] as Map).cast<String, dynamic>();
  final budget = (report['budget'] as Map?)?.cast<String, dynamic>();

  // Kuala Lumpur is UTC+8, all year.
  final generated = DateTime.parse('${report['generatedAt']}').toUtc().add(const Duration(hours: 8));

  DateTime dayOf(Map<String, dynamic> d) => DateTime.parse('${d['date']}');
  final first = daily.isEmpty ? month : dayOf(daily.first);
  final last = daily.isEmpty ? DateTime(month.year, month.month + 1, 0) : dayOf(daily.last);
  final period = '${first.day}–${last.day} ${DateFormat('MMMM yyyy').format(last)}';

  pw.TextStyle sans(double size, {PdfColor color = _ink, bool bold = false}) =>
      pw.TextStyle(font: bold ? fonts.sansBold : fonts.sans, fontSize: size, color: color);
  pw.Widget heading(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 14, bottom: 6),
      child: pw.Text(t, style: pw.TextStyle(font: fonts.serif, fontSize: 13, color: _ink)));
  pw.Widget cell(String t, {bool bold = false, bool right = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: pw.Text(t, style: sans(9.5, bold: bold), textAlign: right ? pw.TextAlign.right : pw.TextAlign.left));
  pw.Widget table(List<List<String>> rows, {bool header = true, bool lastBold = false}) => pw.Table(
        border: const pw.TableBorder(
          top: pw.BorderSide(color: _rule, width: 0.5),
          bottom: pw.BorderSide(color: _rule, width: 0.5),
          horizontalInside: pw.BorderSide(color: _rule, width: 0.5),
        ),
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          for (var c = 1; c < rows.first.length; c++) c: const pw.FlexColumnWidth(1.3),
        },
        children: [
          for (var r = 0; r < rows.length; r++)
            pw.TableRow(children: [
              for (var c = 0; c < rows[r].length; c++)
                cell(rows[r][c],
                    bold: (header && r == 0) || (lastBold && r == rows.length - 1), right: c > 0 && rows[r].length > 2),
            ]),
        ],
      );

  String count(num? v) => v == null ? '—' : NumberFormat.decimalPattern().format(v);
  String dec1(num? v) => v == null ? '—' : v.toStringAsFixed(1);
  String usd(num? v) => v == null ? '—' : v.toStringAsFixed(2);
  String pct(num? v) => v == null ? '—' : '${v.round()}%';

  List<String> line(String label, String key, String Function(num?) fmt, {bool points = false}) => [
        label,
        fmt(_n(cur[key])),
        fmt(_n(prev[key])),
        changeLabel(_n(cur[key]), _n(prev[key]), points: points),
      ];

  // §2 chart
  final peak = daily.fold<num>(0, (m, d) => (_n(d['n']) ?? 0) > m ? _n(d['n'])! : m);
  final peakRow = peak == 0 ? null : daily.firstWhere((d) => _n(d['n']) == peak);
  final caption = peakRow == null
      ? 'Figure 1. Distinct signed-in users per day, admins excluded. Peak: none.'
      : 'Figure 1. Distinct signed-in users per day, admins excluded. '
          'Peak: $peak ${peak == 1 ? 'user' : 'users'} on ${DateFormat('d MMMM').format(dayOf(peakRow))}.';
  final labelDays = {1, 8, 15, 22, last.day};

  final ratedUp = '${rt['up']} / ${rt['down']}';
  final avg = _n(rt['feedbackAvg']);
  final top = (rt['topStyle'] as Map?)?.cast<String, dynamic>();
  final okRate = _n(ai['okRate']);
  final avgMs = _n(ai['avgMs']);
  final budgetLine = [
    if (budget != null) 'Budget USD ${usd(_n(budget['amount']))}; ${budget['pct']}% used.' else 'No budget set.',
    if (okRate != null) 'Success rate ${okRate.toStringAsFixed(1)}%${avgMs != null ? ', average ${(avgMs / 1000).toStringAsFixed(1)} s per call' : ''}.'
    else if (avgMs != null) 'Average ${(avgMs / 1000).toStringAsFixed(1)} s per call.',
  ].join(' ');

  final doc = pw.Document(title: 'ForgeRoom Monthly Report $monthName', author: 'ForgeRoom');
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text('ForgeRoom · Admin console', style: sans(9, color: _grey)),
      pw.SizedBox(height: 6),
      pw.Text('Monthly Report: $monthName', style: pw.TextStyle(font: fonts.serif, fontSize: 24, color: _ink)),
      pw.SizedBox(height: 4),
      pw.Text(
          'Period $period (Kuala Lumpur time). Generated ${DateFormat('d MMMM yyyy, HH:mm').format(generated)}.',
          style: sans(9, color: _grey)),
      pw.SizedBox(height: 6),
      pw.Container(height: 2, color: _ink),
      heading('§1 Summary'),
      table([
        ['Measure', monthName, prevName, 'Change'],
        line('New users', 'newUsers', count),
        line('Active users (month)', 'activeUsers', count),
        line('Average daily active users', 'avgDailyActive', dec1),
        line('Designs made', 'designs', count),
        line('Estimated AI cost (USD)', 'cost', usd),
        line('Designs liked', 'likedPct', pct, points: true),
      ]),
      heading('§2 Daily active users'),
      if (daily.isEmpty)
        pw.Text('Daily activity is kept for 90 days only.', style: sans(9.5, color: _grey))
      else ...[
        pw.SizedBox(
          height: 120,
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            for (final d in daily)
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                  child: pw.Container(height: peak == 0 ? 0 : 120 * (_n(d['n']) ?? 0) / peak, color: _grey),
                ),
              ),
          ]),
        ),
        pw.Container(height: 0.5, color: _ink),
        pw.SizedBox(height: 3),
        pw.Row(children: [
          for (final d in daily)
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 1),
                child: pw.Center(
                  child: pw.Text(labelDays.contains(dayOf(d).day) ? '${dayOf(d).day}' : '',
                      style: sans(8, color: _grey)),
                ),
              ),
            ),
        ]),
        pw.SizedBox(height: 4),
        pw.Text(caption, style: sans(8.5, color: _grey)),
      ],
      heading('§3 AI usage and cost'),
      table([
        ['Call', 'Count', 'USD'],
        for (final (label, k) in const [
          ('Room analysis (vlm)', 'vlm'),
          ('Design plan (llm)', 'llm'),
          ('Render (image)', 'image'),
          ('IKEA search (ikea)', 'ikea'),
        ])
          [label, count(_n(calls[k])), usd(_n(costs[k]))],
        ['Total', count([for (final k in const ['vlm', 'llm', 'image', 'ikea']) _n(calls[k]) ?? 0].reduce((a, b) => a + b)), usd(_n(ai['total']))],
      ], lastBold: true),
      pw.SizedBox(height: 5),
      pw.Text(budgetLine, style: sans(9.5)),
      heading('§4 Ratings and feedback'),
      table([
        ['Designs rated', count(_n(rt['rated']))],
        ['Liked / disliked', ratedUp],
        ['App rating (${rt['feedbackCount']} reviews)', avg == null ? '—' : '${avg.toStringAsFixed(1)} / 5'],
        ['Support messages', '${rt['support']} (${rt['supportResolved']} resolved)'],
        ['Most used style', top == null ? '—' : '${top['name']} (${top['n']})'],
      ], header: false),
      pw.Spacer(),
      pw.Container(height: 0.5, color: _rule),
      pw.SizedBox(height: 4),
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('AI cost is estimated from fixed per-call rates and is not the provider\'s invoice. AI figures include all accounts.',
            style: sans(8, color: _grey)),
        pw.Text('Page 1 of 1', style: sans(8, color: _grey)),
      ]),
    ]),
  ));
  return doc.save();
}
