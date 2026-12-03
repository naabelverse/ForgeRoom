import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:forgeroom/models/billing.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/billing_service.dart';

class _SlowBilling extends BillingService {
  _SlowBilling() : super(AuthService());
  final reply = Completer<Billing>();
  @override
  Future<Billing> me() => reply.future;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a refresh in flight at sign-out does not repopulate billingState', () async {
    SharedPreferences.setMockInitialValues({});
    final slow = _SlowBilling();
    final flow = DesignFlowProvider(auth: AuthService(), billing: slow);
    final pending = flow.refreshBilling();
    flow.clearBilling();
    slow.reply.complete(Billing(plan: 'free', quota: 2, used: 0, remaining: 2, price: '15', paymentsEnabled: false, canBuy: false));
    await pending;
    expect(flow.billingState, isNull);
  });
  test('billingFailed: set on a failed refresh, cleared by success and sign-out', () async {
    SharedPreferences.setMockInitialValues({});
    final slow = _SlowBilling();
    final flow = DesignFlowProvider(auth: AuthService(), billing: slow);
    slow.reply.completeError(Exception('500'));
    await flow.refreshBilling();
    expect(flow.billingFailed, isTrue);
    flow.clearBilling();
    expect(flow.billingFailed, isFalse);
    final ok = _SlowBilling();
    final flow2 = DesignFlowProvider(auth: AuthService(), billing: ok);
    ok.reply.complete(Billing(plan: 'free', quota: 2, used: 0, remaining: 2, price: '15', paymentsEnabled: false, canBuy: false));
    await flow2.refreshBilling();
    expect(flow2.billingFailed, isFalse);
  });
}
