import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/design_report.dart';
import '../services/design_pdf.dart';
import '../services/event_log.dart';
import '../utils/design_share_text.dart';
import '../utils/theme.dart';
import '../widgets/forge_button.dart';

/// Downloads the design render for the PDF. Null for no url, a non-200
/// answer, a timeout or any other failure: the PDF is then made without it.
Future<Uint8List?> fetchRender(String? url, {http.Client? client}) async {
  if (url == null || url.isEmpty) return null;
  // Runs 10-15: the Share sheet and the PDF each downloaded the ~2 MB render
  // again. On phones read the copy CachedNetworkImage already saved for the
  // result screen (same cache); the web has the browser's HTTP cache.
  if (client == null && !kIsWeb) {
    try {
      final file = await DefaultCacheManager()
          .getSingleFile(url)
          .timeout(const Duration(seconds: 15));
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }
  final c = client ?? http.Client();
  try {
    final res = await c.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
    return res.statusCode == 200 ? res.bodyBytes : null;
  } catch (_) {
    return null;
  } finally {
    if (client == null) c.close();
  }
}

class PdfPreviewScreen extends StatefulWidget {
  const PdfPreviewScreen({
    super.key,
    required this.report,
    @visibleForTesting this.previewOverride,
  });

  final DesignReport report;

  /// Replaces [PdfPreview] (which needs a real platform) in widget tests.
  final Widget? previewOverride;

  @override
  State<PdfPreviewScreen> createState() => _PdfPreviewScreenState();
}

class _PdfPreviewScreenState extends State<PdfPreviewScreen> {
  // Render fetched and fonts loaded once; the PDF is built once.
  late final Future<Uint8List> _pdf = _make();

  Future<Uint8List> _make() async {
    final r = widget.report;
    final render = await fetchRender(r.generatedImageUrl);
    final fonts = await DesignPdfFonts.load();
    return buildDesignPdf(r, fonts: fonts, render: render);
  }

  String get _name => designPdfFileName(widget.report);

  Future<void> _share() async {
    final bytes = await _pdf;
    await Share.shareXFiles([
      XFile.fromData(bytes, mimeType: 'application/pdf', name: _name),
    ]);
  }

  Future<void> _download() async {
    EventLog.add('pdf_download',
        label: widget.report.title, designId: widget.report.id);
    final bytes = await _pdf;
    if (kIsWeb) {
      await Printing.sharePdf(bytes: bytes, filename: _name);
    } else {
      await Printing.layoutPdf(onLayout: (_) => bytes, name: _name);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PDF preview')),
      body: widget.previewOverride ??
          PdfPreview(
            build: (_) => _pdf,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            allowPrinting: false,
            allowSharing: false,
            pdfFileName: _name,
            // Runs 10-15: a bare spinner for ~8 s read as "stuck".
            loadingWidget: Column(mainAxisSize: MainAxisSize.min, children: [
              const CircularProgressIndicator(
                  strokeWidth: 2, color: ForgeColors.clay),
              const SizedBox(height: ForgeSpace.sm),
              Text('Making your PDF…',
                  style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft)),
            ]),
          ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.md,
              ForgeSpace.gutter, ForgeSpace.md),
          decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: ForgeColors.line))),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  // Run 12 (aminah, x1.3): halves cut "Download" to "Downlo...".
                  Expanded(
                    flex: 6,
                    child: SizedBox(
                      height: 52,
                      child: ForgeButton(
                        label: 'Download',
                        icon: Icons.download_outlined,
                        style: ForgeButtonStyle.outline,
                        onPressed: _download,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: SizedBox(
                      height: 52,
                      child: ForgeButton(
                        label: 'Share',
                        icon: Icons.ios_share,
                        onPressed: _share,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: ForgeSpace.xs),
              ForgeButton(
                label: 'Share as text',
                style: ForgeButtonStyle.ghost,
                expand: false,
                onPressed: () {
                  EventLog.add('share_text',
                      label: widget.report.title, designId: widget.report.id);
                  Share.share(designShareText(widget.report));
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
