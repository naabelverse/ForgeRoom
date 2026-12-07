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
}
