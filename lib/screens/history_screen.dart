import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/design_report.dart';
import '../providers/design_flow_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_card.dart';
import '../widgets/section_header.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    await context.read<DesignFlowProvider>().loadHistory();
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<DesignFlowProvider>().history;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ForgeAnimations.fadeInUp(const SectionHeader(
          title: 'History',
          subtitle: 'All your saved designs.',
        )),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator(color: ForgeColors.forgeAmber)),
          )
        else if (history.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: Text('No saved designs yet.',
                style: TextStyle(color: ForgeColors.forgeSlate))),
          )
        else
          ...history.map((r) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _HistoryTile(report: r),
              )),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.report});
  final DesignReport report;

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('d MMM yyyy');
    return ForgeCard(
      child: Row(
        children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              color: ForgeColors.forgeAmber.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.bookmark_outline, color: ForgeColors.forgeAmber),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(report.title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('${report.style} · ${report.roomType}',
                    style: const TextStyle(color: ForgeColors.forgeSlate, fontSize: 12)),
                if (report.createdAt != null)
                  Text(fmt.format(report.createdAt!),
                      style: const TextStyle(color: ForgeColors.forgeSlate, fontSize: 11)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: ForgeColors.forgeSlate),
            onPressed: () async {
              final id = report.id;
              if (id == null) return;
              await context.read<DesignFlowProvider>().deleteFromHistory(id);
            },
          ),
        ],
      ),
    );
  }
}