import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/design_flow_provider.dart';
import '../providers/notifications_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/forge_button.dart';
import 'report_screen.dart';

/// Shows the pipeline's real stages as a checklist, so the wait explains
/// itself: photo → plan → furniture → render.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  // One-shot guard for the `done` transition. A rebuild while we're still on
  // this screen (e.g. another notifyListeners before navigation completes)
  // must not fire the notification or push the report a second time.
  bool _handledDone = false;

  static const _stages = [
    (DesignFlowStage.analyzingImage, 'Reading your room photo'),
    (DesignFlowStage.generatingDesign, 'Writing the design plan'),
    (DesignFlowStage.fetchingProducts, 'Finding IKEA pieces that fit'),
    (DesignFlowStage.renderingImage, 'Rendering the new room'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Consumer<DesignFlowProvider>(
          builder: (context, flow, _) {
            if (flow.stage == DesignFlowStage.done && !_handledDone) {
              _handledDone = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                // Raise the "design ready" notification (OS + in-app) before
                // routing on to the report.
                context.read<NotificationsProvider>().onDesignComplete(flow.report);
                Navigator.pushReplacement(context, ForgeAnimations.fadeThrough(const ReportScreen()));
              });
            }

            if (flow.stage == DesignFlowStage.error) {
              return Padding(
                padding: const EdgeInsets.all(ForgeSpace.gutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    Text('The design did not finish', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: ForgeSpace.lg),
                    ErrorNote(flow.error ?? 'Something went wrong. Please try again.'),
                    const Spacer(),
                    ForgeButton(label: 'Back to the form', onPressed: () => Navigator.pop(context)),
                  ],
                ),
              );
            }

            final current = flow.stage.index;
            return Padding(
              padding: const EdgeInsets.all(ForgeSpace.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  const _ChipPulse(),
                  const SizedBox(height: ForgeSpace.xl),
                  Text('Designing your room', style: Theme.of(context).textTheme.displayMedium),
                  const SizedBox(height: ForgeSpace.sm),
                  Text(
                    'Usually under a minute. The render is the slowest step.',
                    style: ForgeType.ui(fontSize: 15, color: ForgeColors.inkSoft),
                  ),
                  const SizedBox(height: ForgeSpace.xxl),
                  for (final (stage, label) in _stages)
                    _StageRow(label: label, state: stage.index < current ? 1 : (stage.index == current ? 0 : -1)),
                  const Spacer(flex: 2),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// state: 1 done, 0 running, -1 waiting.
class _StageRow extends StatelessWidget {
  const _StageRow({required this.label, required this.state});
  final String label;
  final int state;

  @override
  Widget build(BuildContext context) {
    final Widget mark = switch (state) {
      1 => const Icon(Icons.check_circle, size: 22, color: ForgeColors.green, key: ValueKey(1)),
      0 => const SizedBox(key: ValueKey(0), width: 22, height: 22, child: Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2.4))),
      _ => const Icon(Icons.radio_button_unchecked, size: 22, color: ForgeColors.line, key: ValueKey(-1)),
    };
    return Semantics(
      label: '$label, ${state == 1 ? 'done' : state == 0 ? 'in progress' : 'waiting'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            AnimatedSwitcher(duration: ForgeMotion.fast, child: mark),
            const SizedBox(width: ForgeSpace.md),
            Expanded(
              child: AnimatedDefaultTextStyle(
                duration: ForgeMotion.fast,
                style: ForgeType.ui(
                  fontSize: 16,
                  fontWeight: state == 0 ? FontWeight.w700 : FontWeight.w500,
                  color: state == -1 ? ForgeColors.inkSoft : ForgeColors.ink,
                ),
                child: Text(label),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Five chips lighting up in turn: the brand strip as a working indicator.
class _ChipPulse extends StatefulWidget {
  const _ChipPulse();
  @override
  State<_ChipPulse> createState() => _ChipPulseState();
}

class _ChipPulseState extends State<_ChipPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    const chips = Wordmark.chips;
    return SizedBox(
      width: 150,
      height: 12,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Opacity(
                  opacity: still ? 1 : _level(i),
                  child: ColoredBox(color: chips[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// A soft wave that passes left to right once per cycle.
  double _level(int i) {
    final d = ((_c.value * 5) - i).abs();
    final wrapped = d > 2.5 ? 5 - d : d;
    return (1 - wrapped / 2.5).clamp(0.25, 1.0);
  }
}
