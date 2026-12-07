import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/design_report.dart';
import '../utils/price_format.dart';

const _ink = PdfColor.fromInt(0xFF2B211A);
const _inkSoft = PdfColor.fromInt(0xFF6E5F52);
const _line = PdfColor.fromInt(0xFFE0D4C2);
const _clay = PdfColor.fromInt(0xFFA84E2A);

/// Bundled fonts (static TTFs, no runtime download).
class DesignPdfFonts {
  final pw.Font serif, sans, sansBold;
  const DesignPdfFonts(this.serif, this.sans, this.sansBold);

  static Future<DesignPdfFonts> load() async {
    Future<pw.Font> f(String n) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/$n'));
    return DesignPdfFonts(await f('YoungSerif-Regular.ttf'),
        await f('AlbertSans-Regular.ttf'), await f('AlbertSans-Bold.ttf'));
  }
}

// AI titles can hold / or :, which break the temp file path on Android.
String designPdfFileName(DesignReport r) =>
    'ForgeRoom - ${r.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')}.pdf';

Future<Uint8List> buildDesignPdf(
  DesignReport r, {
  required DesignPdfFonts fonts,
  Uint8List? render,
  DateTime? now,
}) async {
  pw.TextStyle sans(double size, {PdfColor color = _ink, bool bold = false}) =>
      pw.TextStyle(
          font: bold ? fonts.sansBold : fonts.sans, fontSize: size, color: color);
  final serif = pw.TextStyle(font: fonts.serif, fontSize: 28, color: _ink);
  pw.Widget heading(String t) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
      child: pw.Text(t, style: pw.TextStyle(font: fonts.serif, fontSize: 17, color: _ink)));
  pw.Widget row(String a, String b, {bool bold = false}) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _line))),
        child: pw.Row(children: [
          pw.Expanded(child: pw.Text(a, style: sans(12.5, bold: bold))),
          pw.Text(b, style: sans(12.5, bold: bold, color: bold ? _ink : _inkSoft)),
        ]),
      );

  final total = formatEstimatedTotal(r.furniture.map((p) => p.price));
  final allPriced = r.furniture.every((p) => p.price != null);
  final d = r.dimensions.metresLabel;

  final doc = pw.Document(title: r.title, author: 'ForgeRoom');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(36),
    build: (_) => [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('FORGEROOM', style: sans(12, color: _clay, bold: true)),
          pw.Text(DateFormat('d MMM yyyy').format(now ?? DateTime.now()),
              style: sans(12, color: _inkSoft)),
        ],
      ),
      pw.SizedBox(height: 14),
      pw.Wrap(crossAxisAlignment: pw.WrapCrossAlignment.center, spacing: 8, children: [
        pw.Text(r.title, style: serif),
        if (r.isDemo)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: pw.BoxDecoration(
                border: pw.Border.all(color: _clay),
                borderRadius: pw.BorderRadius.circular(10)),
            child: pw.Text('Demo', style: sans(10.5, color: _clay, bold: true)),
          ),
      ]),
      pw.SizedBox(height: 4),
      pw.Text('${r.roomType} · $d · ${r.style}', style: sans(13, color: _inkSoft)),
      if (render != null) ...[
        pw.SizedBox(height: 14),
        pw.Container(
          height: 260,
          alignment: pw.Alignment.center,
          child: pw.Image(pw.MemoryImage(render), fit: pw.BoxFit.contain),
        ),
      ],
      if (r.colorPalette.isNotEmpty) ...[
        heading('Palette'),
        pw.Wrap(spacing: 16, runSpacing: 8, children: [
          for (final c in r.colorPalette)
            pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
              pw.Container(
                width: 16,
                height: 16,
                decoration: pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    color: PdfColor.fromInt(c.color.toARGB32()),
                    border: pw.Border.all(color: _line)),
              ),
              pw.SizedBox(width: 6),
              pw.Text(c.name, style: sans(12)),
            ]),
        ]),
      ],
      heading('Shopping list'),
      for (final p in r.furniture)
        row(p.name, p.price != null ? showPrice(p.price!) : 'Search on IKEA'),
      if (total != null) row('Est. total', allPriced ? total : '$total+', bold: true),
      if (r.budgetRm != null) row('Budget', formatRm(r.budgetRm!)),
      pw.NewPage(),
      heading('Layout'),
      for (var i = 0; i < r.layoutRecommendations.length; i++)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(width: 20, child: pw.Text('${i + 1}.', style: sans(12.5, bold: true))),
            pw.Expanded(child: pw.Text(r.layoutRecommendations[i], style: sans(12.5))),
          ]),
        ),
      heading('Decoration ideas'),
      for (final t in r.decorationIdeas)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.SizedBox(width: 20, child: pw.Text('•', style: sans(12.5, bold: true))),
            pw.Expanded(child: pw.Text(t, style: sans(12.5))),
          ]),
        ),
      pw.SizedBox(height: 24),
      pw.Text('AI can make mistakes. Check the details before you buy.',
          style: sans(10.5, color: _inkSoft)),
    ],
  ));
  return doc.save();
}
