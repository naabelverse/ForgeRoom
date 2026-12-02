import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/billing.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/input_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/billing_service.dart';
import 'package:forgeroom/widgets/paywall_sheet.dart';

class _FakeBilling extends BillingService {
  _FakeBilling(this.result) : super(AuthService());
  final Billing? result; // null = the request fails (HTTP 500)
  @override
  Future<Billing> me() async => result ?? (throw Exception('500'));
}

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

Billing _free(int remaining) => Billing(
      plan: 'free', quota: 2, used: 2 - remaining, remaining: remaining,
      resetsAt: DateTime(2027, 1, 1), price: '15', paymentsEnabled: false, canBuy: false);

Billing _pro(int remaining) => Billing(
      plan: 'pro', quota: 25, used: 25 - remaining, remaining: remaining,
      proUntil: DateTime(2027, 1, 2), price: '15', paymentsEnabled: false, canBuy: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('quotaLine copy', () {
    expect(quotaLine(_free(2)), '');
    expect(quotaLine(_free(1)), 'Uses your last free design this month');
    expect(quotaLine(_pro(1)), 'Uses your last design in this pass');
    expect(quotaLine(_pro(18)), '');
    expect(quotaLine(_free(0)), 'No free designs left. Resets 1 Jan');
    expect(quotaLine(_pro(0)), 'No designs left in this pass. Pro until 2 Jan');
    expect(quotaLine(Billing(plan: 'admin', price: '15', paymentsEnabled: false, canBuy: false)), '');
  });

  Future<DesignFlowProvider> pumpInput(WidgetTester tester, Billing? b, {Billing? served}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final flow = DesignFlowProvider(auth: AuthService(), billing: _FakeBilling(served));
    flow.billingState = b;
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();
    return flow;
  }

  Future<void> fillForm(WidgetTester tester, DesignFlowProvider flow) async {
    flow.roomPhoto = base64Decode(_png);
    flow.setRoomType('Bedroom');
    flow.setStyle('Modern');
    for (final f in tester.widgetList<TextField>(find.byType(TextField)).skip(1).take(3)) {
      f.controller!.text = '3';
    }
    await tester.pump();
  }

  testWidgets('paywall at free 0 shows the title and Pro is coming soon', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () => showPaywall(c, _free(0)), child: const Text('go'))),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Out of free designs until 1 Jan'), findsOneWidget);
    expect(find.text('PRO PASS'), findsOneWidget);
    expect(find.text('RM15'), findsOneWidget);
    expect(find.text('Pro is coming soon'), findsOneWidget);
    await tester.tap(find.text('Maybe later'));
    await tester.pumpAndSettle();
    expect(find.text('Pro is coming soon'), findsNothing);
  });

  testWidgets('tapping the pill with designs left shows Pro and the reset date', (tester) async {
    await pumpInput(tester, _free(1), served: _free(1));
    expect(find.text('1 left'), findsOneWidget);
    expect(find.text('Uses your last free design this month'), findsOneWidget);
    final sem = tester.ensureSemantics();
    expect(tester.getSemantics(find.byType(QuotaPill)), isSemantics(label: '1 free designs left. See plans', isButton: true, hasTapAction: true));
    sem.dispose();
    await tester.tap(find.text('1 left'));
    await tester.pumpAndSettle();
    expect(find.text('ForgeRoom Pro'), findsOneWidget);
    expect(find.text('Free designs reset 1 Jan'), findsOneWidget);
    expect(find.text('PRO PASS'), findsOneWidget);
  });

  testWidgets('Generate at 0 opens the paywall and does not navigate', (tester) async {
    final flow = await pumpInput(tester, _free(0), served: _free(0));
    expect(find.text('No free designs left. Resets 1 Jan'), findsOneWidget);
    expect(find.text('0 left'), findsOneWidget);
    await fillForm(tester, flow);
    await tester.tap(find.text('Generate design'));
    await tester.pumpAndSettle();
    expect(find.text('Out of free designs until 1 Jan'), findsOneWidget);
    expect(find.byType(InputScreen), findsOneWidget);
  });

  testWidgets('billing failed to load: no line, Generate enabled', (tester) async {
    final flow = await pumpInput(tester, null);
    await fillForm(tester, flow);
    expect(find.textContaining('designs left'), findsNothing);
    expect(find.textContaining('No free designs'), findsNothing);
    final btn = tester.widget<FilledButton>(find.ancestor(of: find.text('Generate design'), matching: find.byType(FilledButton)));
    expect(btn.onPressed, isNotNull);
  });
}
