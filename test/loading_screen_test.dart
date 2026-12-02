import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/billing.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/loading_screen.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('each step draws its illustration at full size', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final flow = DesignFlowProvider(auth: AuthService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: LoadingScreen()),
    ));

    final art = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_ArtPainter');
    for (final stage in [
      DesignFlowStage.analyzingImage,
      DesignFlowStage.generatingDesign,
      DesignFlowStage.fetchingProducts,
      DesignFlowStage.renderingImage,
    ]) {
      flow.stage = stage;
      flow.notifyListeners(); // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      await tester.pump(const Duration(seconds: 1));
      final size = tester.getSize(art.last);
      expect(size.width, greaterThan(100), reason: '$stage art is ${size.width}x${size.height}');
    }
  });

  testWidgets('quotaExceeded pops the loading screen and shows the paywall once', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final flow = DesignFlowProvider(auth: AuthService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(ctx, MaterialPageRoute(builder: (_) => const LoadingScreen())),
              child: const Text('start'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('start'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LoadingScreen), findsOneWidget);

    flow.billingState = Billing(
        plan: 'free', quota: 2, used: 2, remaining: 0, resetsAt: DateTime(2027, 1, 1),
        price: '15', paymentsEnabled: false, canBuy: false);
    flow.stage = DesignFlowStage.quotaExceeded;
    flow.notifyListeners(); // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    await tester.pump(); // post-frame callback pops and opens the sheet
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(LoadingScreen), findsNothing);
    expect(find.textContaining('Out of free designs until'), findsOneWidget);
  });
}
