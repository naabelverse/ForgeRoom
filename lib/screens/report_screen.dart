import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/design_report.dart';
import '../providers/design_flow_provider.dart';
import '../providers/notifications_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/color_swatch.dart';
import '../widgets/design_section.dart';
import '../widgets/forge_button.dart';
import '../widgets/product_card.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});
  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  bool _saving = false;
  bool _saved = false;
  String? _saveError;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final flow = context.read<DesignFlowProvider>();
    final notifications = context.read<NotificationsProvider>();
    try {
      final saved = await flow.saveCurrentReport();
      // Promote the notification-feed row from "just generated" to "saved" so
      // it can route to History.
      if (saved != null) await notifications.onDesignSaved(saved);
      if (mounted) setState(() => _saved = true);
    } catch (e) {
      if (mounted) setState(() => _saveError = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _share(DesignReport r) async {
    final buf = StringBuffer()
      ..writeln('ForgeRoom — ${r.title}')
      ..writeln('Room: ${r.roomType} · Style: ${r.style}')
      ..writeln('Dimensions: ${r.dimensions.metresLabel}')
      ..writeln('')
      ..writeln('LAYOUT')
      ..writeln(r.layoutRecommendations.map((s) => '• $s').join('\n'))
      ..writeln('')
      ..writeln('COLOR PALETTE')
      ..writeln(r.colorPalette.map((c) => '• ${c.name} (${c.hex})').join('\n'))
      ..writeln('')
      ..writeln('DECORATION')
      ..writeln(r.decorationIdeas.map((s) => '• $s').join('\n'))
      ..writeln('')
      ..writeln('FURNITURE SUGGESTIONS')
      ..writeln(r.furniture.map((p) => '• ${p.name} (${p.retailer})').join('\n'));
    await Share.share(buf.toString());
  }

  @override
  Widget build(BuildContext context) {
    final flow = context.watch<DesignFlowProvider>();
    final r = flow.report;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your design'),
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close),
          onPressed: () {
            flow.reset();
            Navigator.pop(context);
          },
        ),
        actions: [
          if (r != null) IconButton(tooltip: 'Share', icon: const Icon(Icons.ios_share), onPressed: () => _share(r)),
          const SizedBox(width: ForgeSpace.xs),
        ],
      ),
      bottomNavigationBar: r == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.md, ForgeSpace.gutter, ForgeSpace.md),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: ForgeColors.line))),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_saveError != null) ...[
                      Text(_saveError!, style: ForgeType.ui(fontSize: 13.5, color: ForgeColors.danger)),
                      const SizedBox(height: ForgeSpace.sm),
                    ],
                    ForgeButton(
                      label: _saved ? 'Saved to history' : 'Save to history',
                      icon: _saved ? Icons.check_circle_outline : Icons.bookmark_add_outlined,
                      loading: _saving,
                      onPressed: _saved ? null : _save,
                    ),
                  ],
                ),
              ),
            ),
      body: r == null
          ? Center(child: Text('No design generated.', style: text.bodyLarge?.copyWith(color: ForgeColors.inkSoft)))
          : ListView(
              padding: const EdgeInsets.fromLTRB(ForgeSpace.gutter, ForgeSpace.sm, ForgeSpace.gutter, ForgeSpace.xxl),
              children: [
                if (r.isDemo) ...[
                  Container(
                    padding: const EdgeInsets.all(ForgeSpace.md),
                    decoration: BoxDecoration(color: const Color(0xFFF6EFD9), borderRadius: BorderRadius.circular(ForgeRadius.control)),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, size: 20, color: Color(0xFF6B5310)),
                        const SizedBox(width: ForgeSpace.sm),
                        Expanded(
                          child: Text(
                            'Demo mode: AI is not configured, so this plan is sample data and was not generated from your photo.',
                            style: ForgeType.ui(fontSize: 14, height: 1.4, color: const Color(0xFF4A3A0B)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ForgeSpace.lg),
                ],
                if (r.generatedImageUrl?.isNotEmpty ?? false) ...[
                  ForgeAnimations.fadeInUp(
                    ClipRRect(
                      borderRadius: BorderRadius.circular(ForgeRadius.card),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CachedNetworkImage(
                          imageUrl: r.generatedImageUrl!,
                          fit: BoxFit.cover,
                          fadeInDuration: ForgeMotion.base,
                          placeholder: (_, __) => ChipStrip(colors: r.colorPalette.take(5).map((c) => c.color).toList(), height: double.infinity, gap: 0, radius: 0),
                          errorWidget: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: ForgeSpace.xl),
                ],
                Text(r.title, style: text.headlineLarge),
                const SizedBox(height: ForgeSpace.sm),
                Text(
                  [r.style, r.roomType, r.dimensions.metresLabel].where((s) => s.isNotEmpty).join('  ·  '),
                  style: ForgeType.ui(fontSize: 14.5, color: ForgeColors.inkSoft, fontFeatures: ForgeType.tabular),
                ),
                if (r.colorPalette.isNotEmpty) ...[
                  const SizedBox(height: ForgeSpace.lg),
                  ChipStrip(colors: r.colorPalette.map((c) => c.color).toList(), height: 14, gap: 3),
                ],
                _Title('Shopping list', trailing: r.furniture.isEmpty ? null : '${r.furniture.length} pieces'),
                if (r.furniture.isEmpty)
                  Text('No products matched the design keywords.', style: text.bodyMedium?.copyWith(color: ForgeColors.inkSoft))
                else
                  for (final p in r.furniture)
                    Padding(padding: const EdgeInsets.only(bottom: ForgeSpace.sm), child: ProductCard(product: p)),
                if (r.colorPalette.isNotEmpty) ...[
                  const _Title('Palette'),
                  ColorPaletteStrip(palette: r.colorPalette),
                ],
                if (r.layoutRecommendations.isNotEmpty) ...[
                  const _Title('Layout'),
                  DesignSection(title: 'Layout', items: r.layoutRecommendations),
                ],
                if (r.decorationIdeas.isNotEmpty) ...[
                  const _Title('Decoration ideas'),
                  DesignSection(title: 'Decoration ideas', items: r.decorationIdeas),
                ],
                if (r.vlmAnalysis.isNotEmpty) ...[
                  const _Title('What ForgeRoom saw'),
                  Text(r.vlmAnalysis, style: text.bodyLarge?.copyWith(color: ForgeColors.inkSoft)),
                ],
                const SizedBox(height: ForgeSpace.xl),
                ForgeButton(label: 'Share design', icon: Icons.ios_share, style: ForgeButtonStyle.outline, onPressed: () => _share(r)),
              ],
            ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.title, {this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: ForgeSpace.xxl, bottom: ForgeSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
          if (trailing != null) Text(trailing!, style: ForgeType.ui(fontSize: 14, color: ForgeColors.inkSoft, fontFeatures: ForgeType.tabular)),
        ],
      ),
    );
  }
}
