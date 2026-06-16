import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/design_flow_provider.dart';
import '../providers/notifications_provider.dart';
import '../utils/forge_animations.dart';
import '../utils/theme.dart';
import '../widgets/forge_button.dart';
import 'report_screen.dart';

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

  String _label(DesignFlowStage s) {
    switch (s) {
      case DesignFlowStage.analyzingImage:
        return 'Analyzing your room photo…';
      case DesignFlowStage.generatingDesign:
        return 'Generating your design plan…';
      case DesignFlowStage.fetchingProducts:
        return 'Finding matching furniture…';
      case DesignFlowStage.renderingImage:
        return 'Rendering your room…';
      case DesignFlowStage.done:
        return 'Done.';
      case DesignFlowStage.error:
        return 'Something went wrong.';
      default:
        return 'Starting…';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Consumer<DesignFlowProvider>(
        builder: (context, flow, _) {
          if (flow.stage == DesignFlowStage.done && !_handledDone) {
            _handledDone = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              // Raise the "design ready" notification (OS + in-app) before
              // routing on to the report. Read the provider while this context
              // is still valid.
              context
                  .read<NotificationsProvider>()
                  .onDesignComplete(flow.report);
              Navigator.pushReplacement(
                context,
                ForgeAnimations.fadeThrough(const ReportScreen()),
              );
            });
          }

          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (flow.stage == DesignFlowStage.error) ...[
                    const Icon(Icons.error_outline, size: 56, color: ForgeColors.forgeError),
                    const SizedBox(height: 16),
                    Text(
                      flow.error ?? 'Unknown error',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: ForgeColors.forgeError),
                    ),
                    const SizedBox(height: 24),
                    ForgeButton(
                      label: 'Back',
                      onPressed: () => Navigator.pop(context),
                      style: ForgeButtonStyle.outline,
                    ),
                  ] else ...[
                    const SizedBox(
                      width: 48, height: 48,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: ForgeColors.forgeAmber,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(_label(flow.stage),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    const Text(
                      'This may take a few seconds.',
                      style: TextStyle(color: ForgeColors.forgeSlate),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
