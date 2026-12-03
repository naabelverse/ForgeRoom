import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/payments_screen.dart';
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
              'source': 'bayarcash',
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
    expect(find.text('—'), findsOneWidget);
    expect(find.text('FR-9'), findsOneWidget);
    // Order and Bank stay on one line; the full value is in a tooltip.
    expect(find.byTooltip('FR-9'), findsOneWidget);
    expect(tester.widget<Text>(find.text('FR-9')).maxLines, 1);
  });
}
