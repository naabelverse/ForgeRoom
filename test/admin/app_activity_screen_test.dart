import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/app_activity_screen.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

void main() {
  dotenv.testLoad();

  final now = DateTime.now().toUtc().toIso8601String();
  final summary = {
    'activeToday': 1,
    'active7': 2,
    'active30': 4,
    'totalUsers': 10,
    'dailyActive': [
      for (var i = 0; i < 30; i++)
        {
          'day': DateTime.now().subtract(Duration(days: 29 - i)).toIso8601String().substring(0, 10),
          'n': i == 29 ? 2 : 1
        },
    ],
    'platforms': {'web': 3, 'android': 1, 'ios': 0, 'unknown': 0},
    'versions': [
      {'version': '1.0.1+2', 'n': 1},
    ],
    'features': {'ikea_tap': 4, 'pdf_download': 1, 'share': 0, 'paywall_open': 0},
    'errors': {'count': 3, 'users': 2},
    'security': {'login_failed': 5, 'password_reset_request': 1, 'account_deleted': 1},
  };
  final feed = {
    'items': [
      {
        '_id': 'e1',
        'type': 'ikea_tap',
        'label': 'KIVIK sofa',
        'meta': {},
        'platform': 'web',
        'appVersion': '',
        'createdAt': now,
        'userId': {'_id': 'u1', 'name': 'Aina Rahman', 'email': 'aina@example.com'},
      },
      {
        '_id': 'e2',
        'type': 'app_error',
        'label': 'Boom',
        'meta': {},
        'platform': 'android',
        'appVersion': '1.0.1+2',
        'createdAt': now,
        'userId': null,
      },
      {
        '_id': 'e3',
        'type': 'account_deleted',
        'label': '',
        'meta': {'by': 'admin', 'designs': 2},
        'platform': 'unknown',
        'appVersion': '',
        'createdAt': now,
        'userId': null,
      },
    ],
    'total': 3,
    'page': 1,
    'limit': 20,
  };

  late List<Uri> feedUrls;
  MockClient client({int summaryStatus = 200}) {
    feedUrls = [];
    return MockClient((req) async {
      if (req.url.path.endsWith('/summary')) {
        return summaryStatus == 200 ? jsonResponse(summary) : jsonResponse({'error': 'nope'}, summaryStatus);
      }
      feedUrls.add(req.url);
      return jsonResponse(feed);
    });
  }

  testWidgets('shows the chart caption, tiles and feed rows', (tester) async {
    await pumpAdmin(tester, client(), const AppActivityScreen());
    expect(find.text('Today 1 · this week 2 · this month 4 of 10 users'), findsOneWidget);
    expect(find.text('75% web'), findsOneWidget);
    expect(find.text('IKEA taps'), findsOneWidget);
    expect(find.text('2 users affected · 7 days'), findsOneWidget);
    expect(find.text('Opened an IKEA link'), findsOneWidget);
    expect(find.text('(no account)'), findsOneWidget);
    expect(find.text('Deleted user'), findsOneWidget);
    expect(find.text('Account deleted by an admin, 2 designs'), findsOneWidget);
    for (final tag in ['Feature', 'Error', 'Account']) {
      expect(find.text(tag), findsOneWidget, reason: tag);
    }
  });

  testWidgets('filter chips and dropdowns change the feed query', (tester) async {
    await pumpAdmin(tester, client(), const AppActivityScreen());
    await tester.tap(find.text('Errors'));
    await tester.pumpAndSettle();
    expect(feedUrls.last.queryParameters['group'], 'error');

    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last 30 days').last);
    await tester.pumpAndSettle();
    expect(feedUrls.last.queryParameters['days'], '30');
  });

  testWidgets('a userId filter shows a clearable chip', (tester) async {
    await pumpAdmin(tester, client(), const AppActivityScreen(userId: 'u1', userName: 'Aina Rahman'));
    expect(feedUrls.first.queryParameters['userId'], 'u1');
    expect(find.text('User: Aina Rahman'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    expect(feedUrls.last.queryParameters.containsKey('userId'), isFalse);
    expect(find.text('User: Aina Rahman'), findsNothing);
  });

  testWidgets('tapping a row with a user opens that user; a row without one does nothing', (tester) async {
    final opened = <String>[];
    await pumpAdmin(tester, client(), AppActivityScreen(onOpenUser: opened.add));
    await tester.tap(find.text('Aina Rahman'));
    await tester.pumpAndSettle();
    expect(opened, ['u1']);
    await tester.tap(find.text('(no account)'));
    await tester.pumpAndSettle();
    expect(opened, ['u1']);
  });

  testWidgets('a failed summary still shows the feed', (tester) async {
    await pumpAdmin(tester, client(summaryStatus: 500), const AppActivityScreen());
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Opened an IKEA link'), findsOneWidget);
  });

  test('eventText and platformText', () {
    expect(platformText('ios', '2.0'), 'iOS · 2.0');
    expect(platformText('web', ''), 'Web');
    expect(platformText(null, null), 'Unknown');
    expect(eventKind('login_failed').$1, 'Security');
    expect(eventUser({'type': 'account_deleted'}), 'Deleted user');
  });
}
