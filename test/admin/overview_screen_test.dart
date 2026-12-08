import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/overview_screen.dart';
import 'package:forgeroom/admin/widgets/admin_shell.dart';
import 'package:forgeroom/admin/widgets/admin_widgets.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:forgeroom/admin/report_pdf.dart';

import 'admin_test_utils.dart';
import 'report_pdf_test.dart' show reportFixture;

Map<String, dynamic> statsFixture() => {
      'kpis': {
        'users': 128,
        'newUsers': 9,
        'designs': 342,
        'newDesigns': 41,
        'avgRating': 4.3,
        'ratingCount': 57,
        'activeAnnouncements': 3,
      },
      'series': {
        'designs': [
          for (var i = 0; i < 30; i++) {'date': '2026-11-${(i % 28) + 1}', 'rendered': i % 5, 'textOnly': i % 3},
        ],
        'users': [
          for (var i = 0; i < 30; i++) {'date': '2026-11-${(i % 28) + 1}', 'count': i % 4},
        ],
      },
      'ratings': [2, 3, 6, 18, 28],
      'topStyles': [
        {'name': 'Japandi', 'count': 80},
        {'name': 'Scandinavian', 'count': 64},
      ],
      'topRoomTypes': [
        {'name': 'Living Room', 'count': 120},
      ],
      'latestDesigns': [
        {
          '_id': 'd1',
          'title': 'Calm living room',
          'roomType': 'Living Room',
          'style': 'Japandi',
          'colorPalette': [
            {'name': 'Linen', 'hex': '#EFE6D8'},
            {'name': 'Clay', 'hex': '#A84E2A'},
          ],
          'generatedImageUrl': 'https://api.example/api/images/1',
          'userId': {'name': 'Aina Rahman', 'email': 'aina@example.com'},
          'createdAt': '2026-11-29T02:00:00.000Z',
        },
      ],
      'comments': [
        {
          'rating': 5,
          'comment': 'Love the renders',
          'userId': {'name': 'Daniel Tan'},
          'createdAt': '2026-11-28T02:00:00.000Z',
        },
      ],
      'attention': [
        {
          'level': 'critical',
          'kind': 'system',
          'title': 'Room renders failing',
          'body': '4 room renders failed in the last 24 hours.',
          'meta': 'OpenAI image API',
          'action': 'View API usage',
        },
        {
          'level': 'warning',
          'kind': 'feedback',
          'title': '2★ feedback from Aina',
          'body': 'Too slow',
          'meta': '28 Nov',
          'action': 'View feedback',
          'targetId': 'f1',
        },
        {
          'level': 'warning',
          'kind': 'system',
          'title': 'IKEA search quota at 88%',
          'body': '221 of 250 searches used this month.',
          'meta': 'RapidAPI · resets on the 1st',
          'action': 'View API usage',
        },
      ],
      'budget': {
        'month': '2026-11',
        'claudeCalls': 160,
        'renders': 40,
        'ikeaUsed': 221,
        'ikeaQuota': 250,
        'cost': 4.6,
        'keyExpires': '2027-01-31',
      },
    };

/// Answers /api/admin/funnel with an empty cohort, anything else with [stats].
Object _reply(http.BaseRequest req, [Map<String, dynamic>? stats]) => req.url.path == '/api/admin/funnel'
    ? {
        'month': '2026-11',
        'steps': {'signedUp': 0, 'firstDesign': 0, 'secondDesign': 0, 'pro': 0},
        'gifted': 0,
        'trend': [],
      }
    : (stats ?? statsFixture());

void main() {
  test('sectionForAction maps Open Settings to Settings', () {
    expect(sectionForAction('Open Settings'), AdminSection.settings);
  });

  dotenv.testLoad();

  Widget overview() => OverviewScreen(onNavigate: (_) {}, now: DateTime(2026, 11, 29));

  testWidgets('overview shows KPIs, the alert banner and attention items', (tester) async {
    final client = MockClient((req) async => jsonResponse(_reply(req)));
    await pumpAdmin(tester, client, overview());

    expect(find.text('128'), findsOneWidget);
    expect(find.text('IKEA search quota at 88%'), findsOneWidget);
    expect(find.text('Room renders failing'), findsWidgets); // banner + list
    expect(find.text('Calm living room'), findsOneWidget);
  });

  testWidgets('design ratings card shows liked percentage', (tester) async {
    final fx = statsFixture()
      ..['designRatings'] = {
        'up': 3,
        'down': 1,
        'reasons': {'render_mismatch': 0, 'furniture_fit': 0, 'wrong_style': 0, 'over_budget': 1, 'other': 0},
      };
    await pumpAdmin(tester, MockClient((req) async => jsonResponse(_reply(req, fx))), overview());
    expect(find.text('75%'), findsOneWidget);
    expect(find.textContaining('from 4 ratings'), findsOneWidget);
    expect(find.text('Over my budget'), findsOneWidget);
  });

  testWidgets('design ratings card empty state', (tester) async {
    final fx = statsFixture()..['designRatings'] = {'up': 0, 'down': 0, 'reasons': {}};
    await pumpAdmin(tester, MockClient((req) async => jsonResponse(_reply(req, fx))), overview());
    expect(find.text('No design ratings yet.'), findsOneWidget);
  });

  testWidgets('design ratings View all opens the Design ratings tab', (tester) async {
    final fx = statsFixture()..['designRatings'] = {'up': 1, 'down': 0, 'reasons': {}};
    var opened = 0;
    await pumpAdmin(tester, MockClient((req) async => jsonResponse(_reply(req, fx))),
        OverviewScreen(onNavigate: (_) {}, onOpenDesignRatings: () => opened++, now: DateTime(2026, 11, 29)));
    final viewAll = find.widgetWithText(PillButton, 'View all');
    await tester.ensureVisible(viewAll.last);
    await tester.tap(viewAll.last);
    expect(opened, 1);
  });

  testWidgets('attention tabs filter by kind', (tester) async {
    final client = MockClient((req) async => jsonResponse(_reply(req)));
    await pumpAdmin(tester, client, overview());

    await tester.tap(find.byKey(const Key('attention-tab-feedback')));
    await tester.pumpAndSettle();

    expect(find.text('IKEA search quota at 88%'), findsNothing);
    expect(find.text('2★ feedback from Aina'), findsOneWidget);
  });

  testWidgets('dismissing feedback marks it reviewed', (tester) async {
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      return jsonResponse(req.method == 'PATCH' ? {'feedback': {}} : statsFixture());
    });
    await pumpAdmin(tester, client, overview());

    await tester.ensureVisible(find.byKey(const Key('attention-dismiss-f1')));
    await tester.tap(find.byKey(const Key('attention-dismiss-f1')));
    await tester.pumpAndSettle();

    expect(calls, contains('PATCH /api/admin/feedback/f1 {"reviewed":true}'));
    expect(find.text('2★ feedback from Aina'), findsNothing);
  });

  testWidgets('overview: Monthly report opens a month picker and asks for that month', (tester) async {
    final now = DateTime(2026, 11, 29);
    final asked = <String>[];
    final client = MockClient((req) async {
      if (req.url.path == '/api/admin/report') {
        asked.add('${req.method} ${req.url.path}?${req.url.query}');
        return jsonResponse(reportFixture());
      }
      return jsonResponse(_reply(req));
    });
    await pumpAdmin(tester, client, overview());

    await tester.tap(find.text('Monthly report'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('October 2026').last);
    await tester.pumpAndSettle();
    // The PDF build loads fonts through rootBundle, which needs real async.
    await tester.runAsync(() async {
      await tester.tap(find.text('Download'));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();

    expect(asked, ['GET /api/admin/report?month=${reportMonths(now)[1]}']);
    expect(find.text('Download'), findsNothing); // dialog closed
  });

  testWidgets('monthly report: a malformed report shows a snack and re-enables Download', (tester) async {
    final client = MockClient((req) async =>
        req.url.path == '/api/admin/report' ? jsonResponse({'month': '2026-11'}) : jsonResponse(_reply(req)));
    await pumpAdmin(tester, client, overview());

    await tester.tap(find.text('Monthly report'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Download'));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pumpAndSettle();

    expect(find.text('Could not make the report. Please try again.'), findsOneWidget);
    final btn = tester.widget<PillButton>(find.widgetWithText(PillButton, 'Download'));
    expect(btn.onPressed, isNotNull);
    expect(btn.busy, isFalse);
  });

  testWidgets('overview shows an error state with retry', (tester) async {
    var calls = 0;
    final client = MockClient((req) async {
      if (req.url.path == '/api/admin/funnel') return jsonResponse(_reply(req));
      calls++;
      return calls == 1 ? http.Response('{"error":"Database unavailable"}', 500) : jsonResponse(_reply(req));
    });
    await pumpAdmin(tester, client, overview());

    expect(find.text('Database unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('128'), findsOneWidget);
  });
}
