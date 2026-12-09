import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/payments_screen.dart';
import 'package:forgeroom/admin/widgets/admin_table.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

void main() {
  dotenv.testLoad();

  testWidgets('payments screen shows revenue, abandoned chip, deleted user and missing bank', (tester) async {
    final client = MockClient((req) async => jsonResponse({
          'items': [
            {
              'orderNumber': 'FR-9',
              'userId': null,
              'amount': 19,
              'status': 'pending',
              'abandoned': true,
              'source': 'fpx',
              'createdAt': '2026-11-02T08:00:00.000Z',
            },
          ],
          'total': 1,
          'page': 1,
          'limit': 20,
          'revenueThisMonth': 57,
        }));
    await pumpAdmin(tester, client, const PaymentsScreen());
    expect(find.text('RM57 paid this month'), findsOneWidget);
    expect(find.text('Abandoned'), findsOneWidget);
    expect(find.text('Deleted user'), findsOneWidget);
    expect(find.text('FPX'), findsOneWidget); // pending FPX: no bank yet
    expect(find.text('FR-9'), findsOneWidget);
    // Order and Paid via stay on one line; the full value is in a tooltip.
    expect(find.byTooltip('FR-9'), findsOneWidget);
    expect(tester.widget<Text>(find.text('FR-9')).maxLines, 1);
  });

  testWidgets('Paid via shows the bank, "Admin grant", or the source; no separate Source column', (tester) async {
    Map<String, dynamic> row(String order, String source, [String? bank]) => {
          'orderNumber': order,
          'userId': {'name': 'A'},
          'amount': '9.90',
          'status': 'paid',
          'source': source,
          if (bank != null) 'payerBankName': bank,
          'createdAt': '2026-12-05T08:00:00.000Z',
        };
    final client = MockClient((req) async => jsonResponse({
          'items': [row('FR1', 'fpx', 'Maybank2U'), row('AD1', 'admin'), row('DD1', 'direct_debit')],
          'total': 3,
          'page': 1,
          'limit': 20,
          'revenueThisMonth': '9.90',
        }));
    await pumpAdmin(tester, client, const PaymentsScreen());
    expect(find.text('PAID VIA'), findsOneWidget);
    expect(find.text('SOURCE'), findsNothing);
    expect(find.text('Maybank2U'), findsOneWidget);
    expect(find.byTooltip('Maybank2U'), findsOneWidget);
    expect(find.text('Admin grant'), findsOneWidget);
    expect(find.text('Direct debit'), findsOneWidget);
  });

  testWidgets('Payments header has a CSV export button', (tester) async {
    final client = MockClient((req) async => jsonResponse({'items': [], 'total': 0, 'page': 1, 'limit': 20}));
    await pumpAdmin(tester, client, const PaymentsScreen());
    expect(find.byType(ExportButton), findsOneWidget);
  });

  testWidgets('detail panel: re-check updates the row; refund asks first; admin grants get no buttons', (tester) async {
    final posts = <String>[];
    var row = <String, dynamic>{
      '_id': 'p1',
      'orderNumber': 'FR1',
      'userId': {'name': 'Ali', 'email': 'ali@x.co'},
      'amount': '9.90',
      'status': 'pending',
      'source': 'fpx',
      'createdAt': '2026-12-05T08:00:00.000Z',
    };
    final grant = {...row, '_id': 'p2', 'orderNumber': 'AD1', 'source': 'admin', 'status': 'paid'};
    final client = MockClient((req) async {
      if (req.method == 'POST') {
        posts.add(req.url.path);
        if (req.url.path.endsWith('/recheck')) {
          row = {...row, 'status': 'paid', 'payerBankName': 'SBI Bank A'};
          return jsonResponse({'payment': row, 'result': 'Bayarcash says Successful. Changed from pending to paid.'});
        }
        row = {...row, 'status': 'refunded', 'refundedAt': '2026-12-09T08:00:00.000Z', 'refundedBy': 'a1'};
        return jsonResponse({'payment': row});
      }
      return jsonResponse({'items': [row, grant], 'total': 2, 'page': 1, 'limit': 20});
    });
    await pumpAdmin(tester, client, const PaymentsScreen());

    await tester.tap(find.text('FR1'));
    await tester.pumpAndSettle();
    expect(find.text('Check with Bayarcash'), findsOneWidget);
    expect(find.text('Mark as refunded'), findsNothing); // not paid yet

    await tester.tap(find.text('Check with Bayarcash'));
    await tester.pumpAndSettle();
    expect(posts, ['/api/admin/payments/p1/recheck']);
    expect(find.text('Bayarcash says Successful. Changed from pending to paid.'), findsOneWidget);
    expect(find.text('SBI Bank A'), findsWidgets); // row and panel both updated

    await tester.tap(find.text('Mark as refunded'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as refunded?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(posts.length, 1); // cancelled: nothing sent

    await tester.tap(find.text('Mark as refunded'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark refunded'));
    await tester.pumpAndSettle();
    expect(posts.last, '/api/admin/payments/p1/refund');
    expect(find.text('RM9.90 · refunded'), findsOneWidget);
    expect(find.text('Mark as refunded'), findsNothing);

    await tester.tap(find.text('AD1'));
    await tester.pumpAndSettle();
    expect(find.text('Check with Bayarcash'), findsNothing);
    expect(find.textContaining('Use End Pro'), findsOneWidget);
  });
}
