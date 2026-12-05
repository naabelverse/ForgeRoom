import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/design_ratings_view.dart';
import 'package:forgeroom/admin/screens/feedback_screen.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

Map<String, dynamic> body() => {
      'items': [
        {
          '_id': 'd1',
          'style': 'Japandi',
          'roomType': 'Living Room',
          'userId': {'name': 'Aina Rahman', 'email': 'aina@example.com'},
          'rating': {
            'value': 'down',
            'reasons': ['over_budget', 'wrong_style'],
            'comment': 'Sofa costs too much',
            'ratedAt': '2026-11-28T02:00:00.000Z',
          },
        },
      ],
      'total': 1,
      'page': 1,
      'limit': 20,
      'stats': {
        'up': 3,
        'down': 1,
        'reasons': {
          'render_mismatch': 0,
          'furniture_fit': 0,
          'wrong_style': 1,
          'over_budget': 1,
          'other': 0
        },
        'byStyle': [
          {'style': 'Japandi', 'up': 3, 'total': 4},
        ],
      },
    };

void main() {
  dotenv.testLoad();

  testWidgets('shows rating, reasons, note and style tiles', (tester) async {
    final client = MockClient((req) async => jsonResponse(body()));
    await pumpAdmin(tester, client,
        const SingleChildScrollView(child: DesignRatingsView()));

    expect(find.text('Not quite'), findsWidgets);
    expect(find.textContaining('Over my budget'), findsOneWidget);
    expect(find.text('Sofa costs too much'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
  });

  testWidgets('tapping Liked requests value=up', (tester) async {
    final urls = <Uri>[];
    final client = MockClient((req) async {
      urls.add(req.url);
      return jsonResponse(body());
    });
    await pumpAdmin(tester, client,
        const SingleChildScrollView(child: DesignRatingsView()));
    expect(urls.last.queryParameters.containsKey('value'), isFalse);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Liked'));
    await tester.pumpAndSettle();
    expect(urls.last.queryParameters['value'], 'up');
  });

  testWidgets('Feedback: Export CSV only on App ratings; designTab opens Design ratings', (tester) async {
    final client = MockClient((req) async => jsonResponse(req.url.path.contains('design-ratings')
        ? body()
        : {'items': [], 'total': 0, 'page': 1, 'limit': 20}));
    await pumpAdmin(tester, client, const FeedbackScreen(designTab: true));
    expect(find.text('Sofa costs too much'), findsOneWidget);
    expect(find.text('Export CSV'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'App ratings'));
    await tester.pumpAndSettle();
    expect(find.text('Export CSV'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    final client = MockClient((req) async =>
        jsonResponse({'items': [], 'total': 0, 'page': 1, 'limit': 20}));
    await pumpAdmin(tester, client,
        const SingleChildScrollView(child: DesignRatingsView()));
    expect(find.text('No design ratings match these filters.'), findsOneWidget);
  });

  testWidgets('no overflow at 1024x800', (tester) async {
    final client = MockClient((req) async => jsonResponse(body()));
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpAdmin(tester, client,
        const SingleChildScrollView(child: DesignRatingsView()));
    tester.view.physicalSize = const Size(1024, 800);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
