import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/generations_screen.dart';
import 'package:forgeroom/admin/screens/settings_screen.dart';
import 'package:forgeroom/admin/widgets/admin_widgets.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

Map<String, dynamic> step(int n, String state) => {'n': n, 'state': state};

void main() {
  dotenv.testLoad();

  testWidgets('generations: shows each step and filters to failed', (tester) async {
    final semantics = tester.ensureSemantics();
    final queries = <String>[];
    final backend = MockClient((req) async {
      queries.add(req.url.query);
      return jsonResponse({
        'items': [
          {
            '_id': 'g1',
            'plan': 'free',
            'createdAt': '2026-12-07T13:14:00.000Z',
            'userId': {'name': 'Aina Rahman', 'email': 'aina@example.com'},
            'result': 'given_back',
            'steps': {
              'photo': step(1, 'ok'),
              'plan': step(1, 'ok'),
              'furniture': step(3, 'ok'),
              'render': step(2, 'fail'),
            },
          }
        ],
        'total': 1,
        'page': 1,
        'limit': 20,
      });
    });
    await pumpAdmin(tester, backend, const GenerationsScreen());
    expect(find.text('Given back'), findsOneWidget);
    expect(find.text('✕ 2'), findsOneWidget);
    // The row merges its cells' labels, so a screen reader hears each step's state.
    expect(find.bySemanticsLabel(RegExp('Render: failed, 2 calls')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Furniture: done, 3 calls')), findsOneWidget);

    await tester.tap(find.text('Failed'));
    await tester.pumpAndSettle();
    expect(queries.last, contains('show=failed'));
    semantics.dispose();
  });

  testWidgets('settings: pausing asks first, then saves pause and message', (tester) async {
    final calls = <String>[];
    var paused = false;
    final backend = MockClient((req) async {
      calls.add('${req.method} ${req.body}');
      if (req.method == 'PATCH') paused = req.body.contains('"aiPaused":true') || paused;
      return jsonResponse({
        'settings': {'aiPaused': paused, 'pauseMessage': '', 'imageQuality': 'low', 'updatedAt': null},
        'plan': {'freeQuota': 2, 'proQuota': 25, 'price': '9.90', 'passDays': 30},
      });
    });
    await pumpAdmin(tester, backend, const SettingsScreen());
    expect(find.text('On · users can start new designs'), findsOneWidget);
    expect(find.text('2 designs a month'), findsOneWidget);
    expect(find.text('RM 9.90'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Message users see while paused'), 'Back at 9 pm.');
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('PATCH')), isEmpty); // waits for the dialog
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(calls, contains('PATCH {"aiPaused":true,"pauseMessage":"Back at 9 pm."}'));
    expect(find.text('Paused · new designs are blocked'), findsOneWidget);

    await tester.ensureVisible(find.text('Medium'));
    await tester.tap(find.text('Medium'));
    await tester.pumpAndSettle();
    expect(calls, contains('PATCH {"imageQuality":"medium"}'));
  });

  testWidgets('settings: alert emails switch, last email and test email', (tester) async {
    final calls = <String>[];
    var alertsOn = true;
    final backend = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      if (req.url.path.endsWith('/test-alert')) {
        return jsonResponse({
          'sentTo': ['admin@example.com']
        });
      }
      if (req.method == 'PATCH') alertsOn = !req.body.contains('"alertsOn":false');
      return jsonResponse({
        'settings': {
          'aiPaused': false,
          'pauseMessage': '',
          'imageQuality': 'low',
          'alertsOn': alertsOn,
          'lastAlert': {'title': 'Room renders failing', 'at': '2026-12-08T06:00:00.000Z'},
          'updatedAt': null,
        },
        'alertRecipients': ['admin@example.com'],
        'plan': {'freeQuota': 2, 'proQuota': 25, 'price': '9.90', 'passDays': 30},
      });
    });
    await pumpAdmin(tester, backend, const SettingsScreen());
    expect(find.text('On · sent to admin@example.com'), findsOneWidget);
    expect(find.textContaining('Room renders failing'), findsOneWidget);
    expect(find.text('3+ failed in 24 hours'), findsOneWidget);

    await tester.ensureVisible(find.text('Send a test email'));
    await tester.tap(find.text('Send a test email'));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /api/admin/settings/test-alert {}'));
    expect(find.text('Test email sent to admin@example.com.'), findsOneWidget);

    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(calls, contains('PATCH /api/admin/settings {"alertsOn":false}'));
    expect(find.text('Off · no alert emails are sent'), findsOneWidget);
  });

  Future<List<String>> pumpBudget(WidgetTester tester, num? budget, {Object? cost = 5.29}) async {
    final patches = <String>[];
    final backend = MockClient((req) async {
      if (req.method == 'PATCH') patches.add(req.body);
      return jsonResponse({
        'settings': {
          'aiPaused': false,
          'pauseMessage': '',
          'imageQuality': 'low',
          'alertsOn': true,
          'updatedAt': null,
          'aiBudget': budget,
        },
        'aiCost': cost,
        'alertRecipients': ['admin@example.com'],
        'plan': {'freeQuota': 2, 'proQuota': 25, 'price': '9.90', 'passDays': 30},
      });
    });
    await pumpAdmin(tester, backend, const SettingsScreen());
    return patches;
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('settings: budget card shows use and saves an amount', (tester) async {
    final patches = await pumpBudget(tester, 10);
    expect(find.text(r'$5.29 of $10.00 used this month (52%)'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Monthly AI budget (USD)'), '12.5');
    await tapText(tester, 'Save budget');
    expect(patches, ['{"aiBudget":12.5}']);
  });

  testWidgets('settings: clearing the budget sends null', (tester) async {
    final patches = await pumpBudget(tester, 10);
    await tapText(tester, 'Turn off');
    expect(patches, ['{"aiBudget":null}']);
  });

  testWidgets('settings: budget off says designs are never blocked', (tester) async {
    await pumpBudget(tester, null);
    expect(find.text('No budget set: designs are never blocked for cost.'), findsOneWidget);
    expect(find.text('Turn off'), findsNothing);
  });

  testWidgets('settings: a missing cost says it is not available', (tester) async {
    await pumpBudget(tester, 10, cost: null);
    expect(find.text('Cost this month is not available right now.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('settings: NaN is not sent', (tester) async {
    final patches = await pumpBudget(tester, 10);
    await tester.enterText(find.widgetWithText(TextField, 'Monthly AI budget (USD)'), 'NaN');
    await tapText(tester, 'Save budget');
    expect(find.text('Enter an amount like 10 or 12.50'), findsOneWidget);
    expect(patches, isEmpty);
  });

  testWidgets('settings: more than 2 decimals is not sent (BF)', (tester) async {
    final patches = await pumpBudget(tester, 10);
    await tester.enterText(find.widgetWithText(TextField, 'Monthly AI budget (USD)'), '10.555');
    await tapText(tester, 'Save budget');
    expect(find.text('Enter an amount like 10 or 12.50'), findsOneWidget);
    expect(patches, isEmpty);
  });

  testWidgets('settings: a bad amount is not sent', (tester) async {
    final patches = await pumpBudget(tester, 10);
    await tester.enterText(find.widgetWithText(TextField, 'Monthly AI budget (USD)'), 'abc');
    await tapText(tester, 'Save budget');
    expect(find.text('Enter an amount like 10 or 12.50'), findsOneWidget);
    expect(patches, isEmpty);
  });

  testWidgets('settings: both switches carry a name for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    final backend = MockClient((req) async => jsonResponse({
          'settings': {'aiPaused': false, 'pauseMessage': '', 'imageQuality': 'low', 'alertsOn': true, 'updatedAt': null},
          'plan': {'freeQuota': 2, 'proQuota': 25, 'price': '9.90', 'passDays': 30},
        }));
    await pumpAdmin(tester, backend, const SettingsScreen());
    expect(find.byType(Switch), findsNWidgets(2));
    expect(tester.getSemantics(find.byType(Switch).first), isSemantics(label: 'AI designs', hasToggledState: true));
    expect(tester.getSemantics(find.byType(Switch).last), isSemantics(label: 'Alert emails', hasToggledState: true));
    semantics.dispose();
  });

  testWidgets('settings: payment testers add and remove; server ones have no Remove', (tester) async {
    final calls = <String>[];
    var added = <String>['old@x.co'];
    final backend = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      if (req.method == 'POST') added = [...added, 'penilai@uitm.edu.my'];
      if (req.method == 'DELETE') added = added.where((e) => e != 'old@x.co').toList();
      return jsonResponse({
        'settings': {'aiPaused': false, 'pauseMessage': '', 'imageQuality': 'low', 'updatedAt': null},
        'plan': {'freeQuota': 2, 'proQuota': 25, 'price': '9.90', 'passDays': 30},
        'payTesters': {
          'env': 'sandbox',
          'server': ['server@x.co'],
          'added': added,
        },
      });
    });
    await pumpAdmin(tester, backend, const SettingsScreen());
    expect(find.text('Payment testers'), findsOneWidget);
    expect(find.text('SANDBOX'), findsOneWidget);
    expect(find.text('server@x.co'), findsOneWidget);
    expect(find.bySemanticsLabel('Remove server@x.co'), findsNothing);

    await tester.tap(find.widgetWithText(PillButton, 'Add'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('POST')), isEmpty); // empty field: nothing sent

    await tester.enterText(find.widgetWithText(TextField, 'Email'), ' Penilai@UiTM.edu.my ');
    await tester.ensureVisible(find.widgetWithText(PillButton, 'Add'));
    await tester.tap(find.widgetWithText(PillButton, 'Add'));
    await tester.pumpAndSettle();
    expect(calls, contains('POST /api/admin/settings/pay-testers {"email":"Penilai@UiTM.edu.my"}'));
    expect(find.text('penilai@uitm.edu.my'), findsOneWidget);

    await tester.ensureVisible(find.bySemanticsLabel('Remove old@x.co'));
    await tester.tap(find.bySemanticsLabel('Remove old@x.co'));
    await tester.pumpAndSettle();
    expect(calls, contains('DELETE /api/admin/settings/pay-testers/old%40x.co '));
    expect(find.text('old@x.co'), findsNothing);
  });
}
