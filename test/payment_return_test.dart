import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/billing.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/billing_service.dart';
import 'package:forgeroom/widgets/paywall_sheet.dart';

class _Authed extends AuthService {
  @override
  bool get isAuthenticated => true;
}

/// Serves [replies] in turn (the last one repeats) and a fixed checkout.
class _Billing extends BillingService {
  _Billing(this.replies) : super(AuthService());
  final List<Billing> replies;
  int calls = 0;
  @override
  Future<Billing> me() async => replies[(calls++).clamp(0, replies.length - 1)];
  @override
  Future<({String url, String orderNumber})> checkout() async => (url: 'https://pay.test/pi_1', orderNumber: 'FR1');
}

Billing _b({String plan = 'free', String? order, String? status, bool canBuy = true}) => Billing(
      plan: plan, quota: plan == 'pro' ? 25 : 2, used: 0, remaining: plan == 'pro' ? 25 : 2,
      proUntil: plan == 'pro' ? DateTime(2027, 1, 8) : null, price: '9.90',
      paymentsEnabled: canBuy, canBuy: canBuy, lastOrder: order, lastStatus: status);

String _now() => '${DateTime.now().millisecondsSinceEpoch}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fast = Duration(milliseconds: 1);

  test('startCheckout remembers the order and opens the page in a new tab', () async {
    SharedPreferences.setMockInitialValues({});
    final opened = <String?>[];
    final flow = DesignFlowProvider(auth: _Authed(), billing: _Billing([_b()]));
    await flow.startCheckout(launch: (u, {webOnlyWindowName}) async {
      opened.add(webOnlyWindowName);
      return true;
    });
    expect(opened, [null]);
    expect((await SharedPreferences.getInstance()).getString('pending_payment'), startsWith('FR1|'));
  });

  test('startCheckout falls back to this tab when the pop-up is blocked', () async {
    SharedPreferences.setMockInitialValues({});
    final opened = <String?>[];
    final flow = DesignFlowProvider(auth: _Authed(), billing: _Billing([_b()]));
    await flow.startCheckout(launch: (u, {webOnlyWindowName}) async {
      opened.add(webOnlyWindowName);
      return webOnlyWindowName != null;
    });
    expect(opened, [null, '_self']);
  });

  test('pending order: polls until paid, then says Pro until and forgets the order', () async {
    SharedPreferences.setMockInitialValues({'pending_payment': 'FR1|${_now()}'});
    final billing = _Billing([_b(order: 'FR1', status: 'pending'), _b(plan: 'pro', order: 'FR1', status: 'paid')]);
    final flow = DesignFlowProvider(auth: _Authed(), billing: billing);
    expect(await flow.checkPendingPayment(every: fast), "You're on Pro until 8 Jan");
    expect(billing.calls, 2);
    expect((await SharedPreferences.getInstance()).getString('pending_payment'), isNull);
  });

  test('pending order that failed says so; an older order does not settle it', () async {
    SharedPreferences.setMockInitialValues({'pending_payment': 'FR1|${_now()}'});
    final flow = DesignFlowProvider(
        auth: _Authed(), billing: _Billing([_b(order: 'FR0', status: 'failed'), _b(order: 'FR1', status: 'cancelled')]));
    expect(await flow.checkPendingPayment(every: fast), 'Payment failed or was cancelled');
  });

  test('still pending after 10 polls: no message, order kept for the next resume', () async {
    SharedPreferences.setMockInitialValues({'pending_payment': 'FR1|${_now()}'});
    final billing = _Billing([_b(order: 'FR1', status: 'pending')]);
    final flow = DesignFlowProvider(auth: _Authed(), billing: billing);
    expect(await flow.checkPendingPayment(every: fast), isNull);
    expect(billing.calls, 10);
    expect((await SharedPreferences.getInstance()).getString('pending_payment'), isNotNull);
  });

  test('nothing pending and no link: no request at all; a stale order is dropped', () async {
    final old = DateTime.now().subtract(const Duration(hours: 3)).millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({'pending_payment': 'FR1|$old'});
    final billing = _Billing([_b()]);
    final flow = DesignFlowProvider(auth: _Authed(), billing: billing);
    expect(await flow.checkPendingPayment(every: fast), isNull);
    expect(billing.calls, 0);
    expect((await SharedPreferences.getInstance()).getString('pending_payment'), isNull);
  });

  test('link without a stored order: Pro only when the server says so', () async {
    SharedPreferences.setMockInitialValues({});
    var flow = DesignFlowProvider(auth: _Authed(), billing: _Billing([_b(), _b(plan: 'pro')]));
    expect(await flow.checkPendingPayment(linkStatus: 'success', every: fast), "You're on Pro until 8 Jan");
    flow = DesignFlowProvider(auth: _Authed(), billing: _Billing([_b()]));
    expect(await flow.checkPendingPayment(linkStatus: 'failed', every: fast), 'Payment failed or was cancelled');
  });

  test('signed out: never polls', () async {
    SharedPreferences.setMockInitialValues({'pending_payment': 'FR1|${_now()}'});
    final billing = _Billing([_b()]);
    final flow = DesignFlowProvider(auth: AuthService(), billing: billing);
    expect(await flow.checkPendingPayment(every: fast), isNull);
    expect(billing.calls, 0);
  });

  Future<void> openPaywall(WidgetTester tester, Billing b) async {
    SharedPreferences.setMockInitialValues({});
    final flow = DesignFlowProvider(auth: _Authed(), billing: _Billing([b]));
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: flow,
      child: MaterialApp(
        home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showPaywall(c, b), child: const Text('go')))),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  testWidgets('paywall: buy button only when canBuy, labelled by plan', (tester) async {
    await openPaywall(tester, _b());
    expect(find.text('Get the pass'), findsOneWidget);
    expect(find.text('Pro is coming soon'), findsNothing);
  });

  testWidgets('paywall: Pro sees Buy another pass', (tester) async {
    await openPaywall(tester, _b(plan: 'pro'));
    expect(find.text('Buy another pass'), findsOneWidget);
  });

  testWidgets('paywall: canBuy false keeps Pro is coming soon and no button', (tester) async {
    await openPaywall(tester, _b(canBuy: false));
    expect(find.text('Get the pass'), findsNothing);
    expect(find.text('Pro is coming soon'), findsOneWidget);
  });
}
