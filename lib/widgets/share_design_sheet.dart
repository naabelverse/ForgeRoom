import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../models/design_report.dart';
import '../screens/pdf_preview_screen.dart';
import '../services/event_log.dart';
import '../services/design_pdf.dart';
import '../utils/design_share_text.dart';
import '../utils/theme.dart';
import 'forge_button.dart';

/// One place to share a design: a before/after image card (sent as a PNG),
/// the PDF plan and the plain-text summary.
Future<void> showShareDesignSheet(BuildContext context,
    {required DesignReport report, Uint8List? before}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: ForgeColors.paper,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(ForgeRadius.sheet)),
    ),
    builder: (_) => ShareDesignSheet(report: report, before: before),
  );
}

class ShareDesignSheet extends StatefulWidget {
  const ShareDesignSheet({
    super.key,
    required this.report,
    this.before,
    @visibleForTesting this.render,
  });

  final DesignReport report;

  /// The original room photo; without it the card shows the render alone.
  final Uint8List? before;

  /// Replaces the render download in widget tests.
  final Future<Uint8List?>? render;

  @override
  State<ShareDesignSheet> createState() => _ShareDesignSheetState();
}

class _ShareDesignSheetState extends State<ShareDesignSheet> {
  final _card = GlobalKey();
  late final Future<Uint8List?> _ready = _load();
  bool _busy = false;
  String? _error;

  // The render is downloaded and both photos decoded before Share image is
  // enabled, so the captured card never has a blank half.
  Future<Uint8List?> _load() async {
    final render =
        await (widget.render ?? fetchRender(widget.report.generatedImageUrl));
    if (render == null || !mounted) return render;
    try {
      await Future.wait([
        precacheImage(MemoryImage(render), context),
        if (widget.before != null)
          precacheImage(MemoryImage(widget.before!), context),
      ]);
    } catch (_) {}
    return render;
  }

  Future<void> _shareImage() async {
    EventLog.add('share_image',
        label: widget.report.title, designId: widget.report.id);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final box =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await box.toImage(pixelRatio: 1080 / box.size.width);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      final name = designPdfFileName(widget.report)
          .replaceFirst(RegExp(r'\.pdf$'), '.png');
      await Share.shareXFiles([
        XFile.fromData(data!.buffer.asUint8List(),
            mimeType: 'image/png', name: name),
      ]);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not make the image. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openPdf() {
    EventLog.add('share_pdf',
        label: widget.report.title, designId: widget.report.id);
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(
        builder: (_) => PdfPreviewScreen(report: widget.report)));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
            ForgeSpace.gutter, 0, ForgeSpace.gutter, ForgeSpace.md),
        child: FutureBuilder<Uint8List?>(
          future: _ready,
          builder: (context, snap) {
            final loading = snap.connectionState != ConnectionState.done;
            final render = snap.data;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Run 27: at font x1.3 the sheet fills the screen, so there
                // is no scrim to tap and the drag handle is TalkBack-only.
                Row(
                  children: [
                    Expanded(
                      child: Text('Share your design',
                          style: ForgeType.display(fontSize: 22)),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: ForgeSpace.md),
                // Rounded only on screen: the shared PNG is square-cornered,
                // so chat apps show no transparent corners.
                Container(
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(ForgeRadius.card),
                    border: Border.all(color: ForgeColors.line),
                  ),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(ForgeRadius.card)),
                  clipBehavior: Clip.antiAlias,
                  child: RepaintBoundary(
                    key: _card,
                    // AX (run 21): the card is drawn full size while the
                    // render loads, so nothing below it jumps when it lands.
                    child: _ShareCard(
                      report: r,
                      render: render,
                      before: widget.before,
                      placeholder: Center(
                        child: loading
                            // Runs 10-15: a bare spinner read as "stuck".
                            ? Column(mainAxisSize: MainAxisSize.min, children: [
                                const CircularProgressIndicator(
                                    strokeWidth: 2, color: ForgeColors.clay),
                                const SizedBox(height: ForgeSpace.sm),
                                Text('Loading picture…',
                                    style: ForgeType.ui(
                                        fontSize: 14,
                                        color: ForgeColors.inkSoft)),
                              ])
                            : Text("The image isn't available right now.",
                                style: ForgeType.ui(
                                    fontSize: 14, color: ForgeColors.inkSoft)),
                      ),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: ForgeSpace.sm),
                  Text(_error!,
                      style: ForgeType.ui(
                          fontSize: 13.5, color: ForgeColors.danger)),
                ],
                const SizedBox(height: ForgeSpace.md),
                ForgeButton(
                  label: 'Share image',
                  icon: Icons.image_outlined,
                  loading: _busy,
                  onPressed: render == null ? null : _shareImage,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ForgeButton(
                        label: 'PDF plan',
                        icon: Icons.picture_as_pdf_outlined,
                        style: ForgeButtonStyle.outline,
                        onPressed: _openPdf,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ForgeButton(
                        label: 'As text',
                        icon: Icons.notes,
                        style: ForgeButtonStyle.outline,
                        onPressed: () {
                          EventLog.add('share_text',
                              label: r.title, designId: r.id);
                          Share.share(designShareText(r));
                        },
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The card that is shared: original | render, then the title, a
/// "Made with ForgeRoom" line and the palette.
class _ShareCard extends StatelessWidget {
  const _ShareCard(
      {required this.report,
      required this.render,
      required this.before,
      required this.placeholder});
  final DesignReport report;
  final Uint8List? render;
  final Uint8List? before;

  /// Fills the photo area while [render] is null.
  final Widget placeholder;

  @override
  Widget build(BuildContext context) {
    final before = this.before, render = this.render;
    final palette = report.colorPalette.map((c) => c.color).toList();
    return ColoredBox(
      color: ForgeColors.chalk,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: render == null
                ? placeholder
                : before == null
                ? _Photo(render, null)
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _Photo(before, 'Before')),
                      const SizedBox(
                          width: 2,
                          child: ColoredBox(color: ForgeColors.paper)),
                      Expanded(child: _Photo(render, 'After')),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(report.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: ForgeType.display(fontSize: 16)),
                      const SizedBox(height: 2),
                      Text('Made with ForgeRoom',
                          style: ForgeType.ui(
                              fontSize: 12, color: ForgeColors.inkSoft)),
                    ],
                  ),
                ),
                // Every colour gets a dot, ringed like the result header's, so
                // a pale one (run 27: #EFE4CE) does not vanish into the card.
                if (palette.isNotEmpty)
                  SizedBox(
                    width: 20 + 14.0 * (palette.length - 1),
                    height: 20,
                    child: Stack(
                      children: [
                        for (final (i, c) in palette.indexed)
                          Positioned(
                            left: 14.0 * i,
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                  color: c,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: ForgeColors.chalk, width: 2),
                                  boxShadow: [
                                    BoxShadow(
                                        color: ForgeColors.ink
                                            .withValues(alpha: 0.22),
                                        spreadRadius: 1)
                                  ]),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.bytes, this.label);
  final Uint8List bytes;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
        if (label != null)
          Positioned(
            left: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: ForgeColors.ink.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(999)),
              child: Text(label!,
                  style: ForgeType.ui(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ForgeColors.forgeCream)),
            ),
          ),
      ],
    );
  }
}
