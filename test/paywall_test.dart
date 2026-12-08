import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/billing.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/screens/input_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/event_log.dart';
import 'package:forgeroom/services/billing_service.dart';
import 'package:forgeroom/utils/theme.dart';
import 'package:forgeroom/widgets/paywall_sheet.dart';

class _FakeBilling extends BillingService {
  _FakeBilling(this.result) : super(AuthService());
  final Billing? result; // null = the request fails (HTTP 500)
  @override
  Future<Billing> me() async => result ?? (throw Exception('500'));
}

/// Fails the first call, then serves [then].
class _FlakyBilling extends BillingService {
  _FlakyBilling(this.then) : super(AuthService());
  final Billing then;
  int calls = 0;
  @override
  Future<Billing> me() async => ++calls == 1 ? throw Exception('500') : then;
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

  tearDown(EventLog.reset);

  testWidgets('showPaywall records paywall_open', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () => showPaywall(c, _free(0)), child: const Text('go'))),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(EventLog.pending.single, {'type': 'paywall_open'});
  });

  test('quotaLine copy', () {
    expect(quotaLine(_free(2)), '');
    expect(quotaLine(_free(1)), 'Uses your last free design this month');
    expect(quotaLine(_pro(1)), 'Uses your last design in this pass');
    expect(quotaLine(_pro(18)), '');
    expect(quotaLine(_free(0)), 'No free designs left. Next 2 on 1 Jan.');
    expect(quotaLine(_pro(0)), 'No designs left in this pass.\nRenew your pass to keep designing.');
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
    expect(find.text('No free designs left'), findsOneWidget);
    expect(find.text('PRO PASS'), findsOneWidget);
    expect(find.text('RM 15'), findsOneWidget);
    // Free designs never carry over; only an active pass's do, and only if bought before it ends.
    expect(find.text('One payment with FPX, no auto-renew. Buy again before it ends to keep your unused designs.'), findsOneWidget);
    expect(find.text('Pro is coming soon'), findsOneWidget);
    await tester.tap(find.text('Maybe later'));
    await tester.pumpAndSettle();
    expect(find.text('Pro is coming soon'), findsNothing);
  });

  testWidgets('pro footer: carry-over count, singular at 1, left out at 0', (tester) async {
    for (final (left, text) in [
      (25, 'Starts today. Your 25 designs left carry over. One payment with FPX, no auto-renew.'),
      (1, 'Starts today. Your 1 design left carries over. One payment with FPX, no auto-renew.'),
      (0, 'Starts today. One payment with FPX, no auto-renew.'),
    ]) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(left),
        home: Builder(builder: (c) => TextButton(onPressed: () => showPaywall(c, _pro(left)), child: const Text('go'))),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget, reason: '$left left');
    }
  });

  testWidgets('tapping the pill with designs left shows Pro and the reset date', (tester) async {
    await pumpInput(tester, _free(1), served: _free(1));
    expect(find.text('1 left'), findsOneWidget);
    expect(find.text('Uses your last free design this month'), findsOneWidget);
    final sem = tester.ensureSemantics();
    expect(tester.getSemantics(find.byType(QuotaPill)), isSemantics(label: '1 free design left. See plans', isButton: true, hasTapAction: true));
    sem.dispose();
    await tester.tap(find.text('1 left'));
    await tester.pumpAndSettle();
    expect(find.text('ForgeRoom Pro'), findsOneWidget);
    expect(find.text('Next 2 free designs on 1 Jan, and on the 1st of every month.'), findsOneWidget);
    expect(find.text('PRO PASS'), findsOneWidget);
  });

  // Run 22, farid 43 (mockup B): at 0 left the bar's button is See plans,
  // even with the form complete, and opens the plans sheet without navigating.
  testWidgets('at 0 left the bar button is See plans and opens the plans sheet', (tester) async {
    final flow = await pumpInput(tester, _free(0), served: _free(0));
    expect(find.text('No free designs left. Next 2 on 1 Jan.'), findsOneWidget);
    expect(find.text('0 left'), findsOneWidget);
    expect(find.text('Add a photo (+3)'), findsNothing);
    await fillForm(tester, flow);
    expect(find.text('Generate design'), findsNothing);
    expect(find.text('See plans'), findsOneWidget);
    await tester.tap(find.text('See plans'));
    await tester.pumpAndSettle();
    expect(find.text('No free designs left'), findsOneWidget);
    expect(find.byType(InputScreen), findsOneWidget);
  });

  testWidgets('with designs left there is no See plans button', (tester) async {
    await pumpInput(tester, _free(1), served: _free(1));
    expect(find.text('See plans'), findsNothing);
    expect(find.text('Add a photo (+3)'), findsOneWidget);
  });

  testWidgets('billing failed to load: no line, Generate enabled', (tester) async {
    final flow = await pumpInput(tester, null);
    await fillForm(tester, flow);
    expect(find.textContaining('designs left'), findsNothing);
    expect(find.textContaining('No free designs'), findsNothing);
    final btn = tester.widget<FilledButton>(find.ancestor(of: find.text('Generate design'), matching: find.byType(FilledButton)));
    expect(btn.onPressed, isNotNull);
  });
  testWidgets('pro paywall: end date in the subtitle, short note', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () => showPaywall(c, _pro(0)), child: const Text('go'))),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Your pass ends 2 Jan'), findsOneWidget);
    expect(find.text("New passes aren't available right now."), findsOneWidget);
  });

  testWidgets('pill at 0 left is clay; at 1 left it is plain', (tester) async {
    Future<(Color, Color)> look(Billing b) async {
      await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: Scaffold(body: QuotaPill(b))));
      final box = tester.widget<Container>(find.descendant(of: find.byType(QuotaPill), matching: find.byType(Container)).first);
      final edge = ((box.decoration as BoxDecoration).border as Border).top.color;
      final text = tester.widget<Text>(find.textContaining(' left')).style!.color!;
      return (edge, text);
    }
    expect(await look(_free(0)), (ForgeColors.clay, ForgeColors.clay));
    expect(await look(_free(1)), (ForgeColors.line, ForgeColors.ink));
  });

  testWidgets('free plan with a big quota shows no PRO prefix', (tester) async {
    final b = Billing(plan: 'free', quota: 10, used: 2, remaining: 8, price: '15', paymentsEnabled: false, canBuy: false);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: QuotaPill(b))));
    expect(find.text('PRO · '), findsNothing);
    expect(find.text('8 left'), findsOneWidget);
  });

  testWidgets('billing failed: retry pill, tap re-fetches and shows the plan', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final flaky = _FlakyBilling(_free(2));
    final flow = DesignFlowProvider(auth: AuthService(), billing: flaky);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(QuotaRetryPill), findsOneWidget);
    final sem = tester.ensureSemantics();
    expect(tester.getSemantics(find.byType(QuotaRetryPill)),
        isSemantics(label: "Couldn't load your plan. Try again", isButton: true, hasTapAction: true));
    sem.dispose();
    await tester.tap(find.text('Plan · Retry'));
    await tester.pumpAndSettle();
    expect(flaky.calls, 2);
    expect(find.byType(QuotaRetryPill), findsNothing);
    expect(find.text('2 left'), findsOneWidget);
  });

  // Run 20, farid 09-11, 36, 37: the quota line appearing once billing loaded,
  // and the photo card growing once a photo was picked, moved the Gallery button
  // and the room types under a fast tap. Run 22, farid 43: so did the See plans
  // row at 0 left.
  testWidgets('create form does not move when billing loads or a photo is added', (tester) async {
    // Not a failed load: the wider retry pill may rewrap the title once.
    for (final served in [_free(2), _free(1), _free(0)]) {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(600, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final flow = DesignFlowProvider(auth: AuthService(), billing: _FakeBilling(served));
      await tester.pumpWidget(ChangeNotifierProvider.value(
        key: ValueKey(served.remaining),
        value: flow,
        child: const MaterialApp(home: Scaffold(body: InputScreen())),
      ));
      double roomTop() => tester.getRect(find.text('Room type')).top;
      final loading = roomTop();
      await tester.pumpAndSettle();
      expect(roomTop(), loading, reason: 'billing ${served.remaining} moved the form');
      flow.setPhoto(base64Decode(_png));
      await tester.pumpAndSettle();
      expect(roomTop(), loading, reason: 'the photo moved the form');
    }
  });
  testWidgets('picking a style does not move the form; Clear still works (run 27)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final flow = DesignFlowProvider(auth: AuthService(), billing: _FakeBilling(_free(2)));
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: const MaterialApp(home: Scaffold(body: InputScreen())),
    ));
    await tester.pumpAndSettle();
    double aboutTop() => tester.getRect(find.text('About the room')).top;
    final before = aboutTop();
    await tester.tap(find.text('Scandinavian'));
    await tester.pumpAndSettle();
    expect(flow.style, 'Scandinavian');
    expect(aboutTop(), before, reason: "'Clear' appearing moved the form");
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(flow.style, isEmpty);
    expect(aboutTop(), before);
  });
}
