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
import '../widgets/forge_card.dart';
import '../widgets/product_card.dart';
import '../widgets/section_header.dart';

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
    setState(() { _saving = true; _saveError = null; });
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Your design'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () { flow.reset(); Navigator.pop(context); },
        ),
        actions: [
          if (r != null)
            IconButton(
              icon: const Icon(Icons.ios_share),
              onPressed: () => _share(r),
            ),
        ],
      ),
      body: r == null
          ? const Center(child: Text('No design generated.'))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (r.isDemo)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.brown),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Demo mode: AI is not configured, so this plan is '
                            'sample data and was not generated from your photo.',
                            style: TextStyle(color: Colors.brown),
                          ),
                        ),
                      ],
                    ),
                  ),
                ForgeAnimations.fadeInUp(SectionHeader(
                  title: r.title,
                  subtitle: '${r.style} · ${r.roomType}',
                )),
                if (r.generatedImageUrl?.isNotEmpty ?? false)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CachedNetworkImage(
                          imageUrl: r.generatedImageUrl!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) =>
                              const Center(child: CircularProgressIndicator()),
                          errorWidget: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ForgeAnimations.fadeInUp(
                  delay: const Duration(milliseconds: 60),
                  ForgeCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Room analysis',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        Text(r.vlmAnalysis,
                            style: const TextStyle(color: ForgeColors.forgeSlate, height: 1.4)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ForgeAnimations.fadeInUp(
                  delay: const Duration(milliseconds: 120),
                  DesignSection(
                    title: 'Layout recommendations',
                    icon: Icons.view_quilt_outlined,
                    items: r.layoutRecommendations,
                  ),
                ),
                const SizedBox(height: 16),
                ForgeAnimations.fadeInUp(
                  delay: const Duration(milliseconds: 160),
                  ColorPaletteStrip(palette: r.colorPalette),
                ),
                const SizedBox(height: 16),
                ForgeAnimations.fadeInUp(
                  delay: const Duration(milliseconds: 200),
                  DesignSection(
                    title: 'Decoration ideas',
                    icon: Icons.local_florist_outlined,
                    items: r.decorationIdeas,
                  ),
                ),
                const SizedBox(height: 16),
                Text('Furniture suggestions',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                ...r.furniture.map((p) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ProductCard(product: p),
                    )),
                if (r.furniture.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('No products matched the design keywords.',
                        style: TextStyle(color: ForgeColors.forgeSlate)),
                  ),
                const SizedBox(height: 24),
                if (_saveError != null) ...[
                  Text(_saveError!,
                      style: const TextStyle(color: ForgeColors.forgeError)),
                  const SizedBox(height: 12),
                ],
                ForgeButton(
                  label: _saved ? 'Saved to history' : 'Save to history',
                  icon: _saved ? Icons.check_circle_outline : Icons.bookmark_add_outlined,
                  loading: _saving,
                  onPressed: _saved ? null : _save,
                ),
                const SizedBox(height: 12),
                ForgeButton(
                  label: 'Share design',
                  icon: Icons.share_outlined,
                  onPressed: () => _share(r),
                  style: ForgeButtonStyle.outline,
                ),
                const SizedBox(height: 32),
              ],
            ),
    );
  }
}