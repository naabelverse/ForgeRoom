import 'dart:ui' show SemanticsFlag;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/providers/design_flow_provider.dart';
import 'package:forgeroom/providers/notifications_provider.dart';
import 'package:forgeroom/screens/profile_screen.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/widgets/paywall_sheet.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _free = {
  'plan': 'free', 'quota': 2, 'used': 1, 'remaining': 1,
  'resetsAt': '2027-01-01T00:00:00.000Z', 'price': '9.90',
  'paymentsEnabled': true, 'canBuy': true, 'payments': [],
};
final _pro = {
  'plan': 'pro', 'quota': 25, 'used': 3, 'remaining': 22,
  'proUntil': '2027-01-02T12:00:00.000Z', 'price': '9.90',
  'paymentsEnabled': true, 'canBuy': true,
  'payments': [
    {'amount': '9.90', 'status': 'paid', 'source': 'toyyibpay', 'createdAt': '2026-12-03T12:00:00.000Z'},
    {'amount': '0.00', 'status': 'paid', 'source': 'admin', 'createdAt': '2026-11-03T12:00:00.000Z'},
    {'amount': '9.90', 'status': 'pending', 'source': 'toyyibpay', 'createdAt': '2026-10-03T12:00:00.000Z'},
  ],
};

Future<DesignFlowProvider> open(WidgetTester tester, Map<String, dynamic> billing) async {
  SharedPreferences.setMockInitialValues({
    'forge_auth_token': 'tok',
    'forge_auth_user': jsonEncode({'_id': 'u1', 'name': 'Aina', 'email': 'a@b.co'}),
  });
  final auth = AuthService();
  await auth.loadSession();
  final flow = DesignFlowProvider(auth: auth);
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthNotifier(auth)),
      ChangeNotifierProvider<DesignFlowProvider>.value(value: flow),
      ChangeNotifierProvider(create: (_) => NotificationsProvider()),
    ],
    child: const MaterialApp(home: ProfileScreen()),
  ));
  await tester.pumpAndSettle();
  return flow;
}

http.Client mock(Map<String, dynamic> billing) => MockClient((req) async {
      if (req.url.path == '/api/billing/me') {
        return http.Response(jsonEncode(billing), 200);
      }
      return http.Response('{}', 200);
    });

void main() {
  dotenv.testLoad();

  testWidgets('free plan shows the plain ticket and Upgrade to Pro', (tester) async {
    await http.runWithClient(() async {
      await open(tester, _free);
      expect(find.text('Plan'), findsOneWidget);
      expect(find.text('FREE'), findsOneWidget);
      expect(find.text('Next 2 on 1 Jan'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text(' of 2 designs left'), findsOneWidget);
      expect(find.text('2 free designs a month'), findsOneWidget);
      expect(tester.widget<PassTicket>(find.byType(PassTicket)).plain, isTrue);
      expect(find.text('Upgrade to Pro'), findsOneWidget);
    }, () => mock(_free));
  });

  testWidgets('pro plan shows the pass ticket and the payment rows', (tester) async {
    await http.runWithClient(() async {
      await open(tester, _pro);
      expect(find.text('PRO PASS'), findsOneWidget);
      expect(find.text('Until 2 Jan'), findsOneWidget);
      expect(find.text('22'), findsOneWidget);
      expect(find.text(' of 25 designs left'), findsOneWidget);
      expect(find.textContaining('days left'), findsOneWidget);
      expect(find.text('ForgeRoom Pro'), findsOneWidget);
      expect(tester.widget<PassTicket>(find.byType(PassTicket)).plain, isFalse);
      expect(find.text('Buy another pass'), findsOneWidget);
      expect(find.text('3 Dec 2026 · RM 9.90 · Paid'), findsOneWidget);
      expect(find.text('3 Nov 2026 · RM 0.00 · Granted'), findsOneWidget);
      expect(find.text('3 Oct 2026 · RM 9.90 · Pending'), findsOneWidget);
      // Rows sit at the card's left padding, not centred.
      final ticketLeft = tester.getTopLeft(find.byType(PassTicket)).dx;
      expect(tester.getTopLeft(find.text('3 Dec 2026 · RM 9.90 · Paid')).dx, lessThan(ticketLeft + 40));
    }, () => mock(_pro));
  });

  testWidgets('free: no Upgrade to Pro while passes cannot be bought', (tester) async {
    final free = {..._free, 'canBuy': false};
    await http.runWithClient(() async {
      await open(tester, free);
      expect(find.text('FREE'), findsOneWidget);
      expect(find.text('Upgrade to Pro'), findsNothing);
    }, () => mock(free));
  });

  testWidgets('pro: no Buy another pass while passes cannot be bought', (tester) async {
    final pro = {..._pro, 'canBuy': false};
    await http.runWithClient(() async {
      await open(tester, pro);
      expect(find.text('PRO PASS'), findsOneWidget);
      expect(find.text('Buy another pass'), findsNothing);
      expect(find.text('3 Nov 2026 · RM 0.00 · Granted'), findsOneWidget);
      // Without the buy item the card must still span the section, like the ticket.
      final card = find.ancestor(
          of: find.text('3 Nov 2026 · RM 0.00 · Granted'),
          matching: find.byWidgetPredicate((w) =>
              w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color == Colors.white)).first;
      expect(tester.getSize(card).width, tester.getSize(find.byType(PassTicket)).width);
    }, () => mock(pro));
  });

  // Tester finding: the ticket looked like a card but did nothing when tapped.
  for (final (name, plan) in [('free', _free), ('pro', _pro)]) {
    testWidgets('tapping the $name ticket opens the plans sheet', (tester) async {
      final billing = {...plan, 'canBuy': false};
      await http.runWithClient(() async {
        await open(tester, billing);
        await tester.tap(find.byType(PassTicket));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
      }, () => mock(billing));
    });
  }

  // Tester finding BJ: the ticket's progress bar made "See plans" read as a progressbar.
  for (final (name, plan) in [('free', _free), ('pro', _pro)]) {
    testWidgets('the $name ticket reads as a See plans button, not a progress bar', (tester) async {
      final handle = tester.ensureSemantics();
      await http.runWithClient(() async {
        await open(tester, plan);
        final data = tester.getSemantics(find.bySemanticsLabel(RegExp('See plans'))).getSemanticsData();
        expect(data.hasFlag(SemanticsFlag.isButton), isTrue);
        expect(data.value, isEmpty);
      }, () => mock(plan));
      handle.dispose();
    });
  }

  testWidgets('admin sees only the plan name', (tester) async {
    final admin = {..._free, 'plan': 'admin', 'quota': null, 'used': null, 'remaining': null};
    await http.runWithClient(() async {
      await open(tester, admin);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Upgrade to Pro'), findsNothing);
    }, () => mock(admin));
  });

  testWidgets('sign out clears billing', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/google_sign_in'), (_) async => null);
    await http.runWithClient(() async {
      final flow = await open(tester, _free);
      expect(flow.billingState, isNotNull);
      await tester.scrollUntilVisible(find.text('Sign out'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();
      expect(flow.billingState, isNull);
    }, () => mock(_free));
  });
  testWidgets('billing failed: Profile says so and Try again re-fetches', (tester) async {
    var calls = 0;
    await http.runWithClient(() async {
      final flow = await open(tester, _free);
      expect(flow.billingFailed, isTrue);
      expect(find.text("Couldn't load your plan."), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(flow.billingFailed, isFalse);
      expect(find.text("Couldn't load your plan."), findsNothing);
      expect(find.text('FREE'), findsOneWidget);
    }, () => MockClient((req) async {
          if (req.url.path == '/api/billing/me') {
            return ++calls == 1 ? http.Response('{}', 500) : http.Response(jsonEncode(_free), 200);
          }
          return http.Response('{}', 200);
        }));
    expect(calls, 2);
  });
}
