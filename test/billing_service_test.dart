import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:forgeroom/models/billing.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/billing_service.dart';

const _free =
    '{"plan":"free","quota":3,"used":3,"remaining":0,"resetsAt":"2026-12-31T00:00:00.000Z","proUntil":null,"price":"RM9.90","paymentsEnabled":true,"canBuy":true}';

void main() {
  dotenv.testLoad();
  final svc = BillingService(AuthService());

  // Tester finding (run 6): the free reset is midnight KL on the 1st
  // (16:00Z the day before), so a phone outside UTC+8 showed "Resets 31 Dec".
  test('resetsAt is the KL calendar date, whatever the phone time zone', () {
    final b = Billing.fromJson({
      'plan': 'free', 'quota': 2, 'used': 0, 'remaining': 2,
      'resetsAt': '2026-12-31T16:00:00.000Z', 'price': '9.90',
    });
    expect(b.resetsAt, DateTime.utc(2027, 1, 1));
  });

  test('startGeneration returns the id on 201', () async {
    final id = await http.runWithClient(
        svc.startGeneration,
        () => MockClient((_) async => http.Response(
            '{"generationId":"g1","billing":$_free}', 201)));
    expect(id, 'g1');
  });

  test('startGeneration throws QuotaExceeded with billing on 402', () async {
    final f = http.runWithClient(
        svc.startGeneration,
        () => MockClient((_) async => http.Response(
            '{"error":"x","code":"quota_exceeded","billing":$_free}', 402)));
    await expectLater(
        f,
        throwsA(isA<QuotaExceeded>()
            .having((e) => e.billing.isOut, 'isOut', isTrue)
            .having((e) => e.billing.payments, 'payments', isEmpty)));
  });

  test('me parses plan, quota, dates and payments', () async {
    final b = await http.runWithClient(
        svc.me,
        () => MockClient((req) async {
              expect(req.url.path, '/api/billing/me');
              return http.Response(
                  '{"plan":"pro","quota":30,"used":2,"remaining":28,"resetsAt":"2026-12-31T00:00:00.000Z","proUntil":"2027-01-15T00:00:00.000Z","price":"RM9.90","paymentsEnabled":true,"canBuy":false,"lastPayment":null,"payments":[{"orderNumber":"A1","amount":"RM9.90","status":"paid","source":"billplz","createdAt":"2026-12-01T00:00:00.000Z","periodEnd":null}]}',
                  200);
            }));
    expect(b.isPro, isTrue);
    expect(b.remaining, 28);
    expect(b.proUntil, DateTime.utc(2027, 1, 15).toLocal());
    expect(b.payments.single.status, 'paid');
  });
}
