import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/designs_screen.dart';
import 'package:forgeroom/utils/theme.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

Future<void> _open(WidgetTester tester, Map<String, dynamic> detail) async {
  final row = {'_id': 'd1', 'title': 'Calm den', 'roomType': 'Bedroom', 'style': 'Modern'};
  final client = MockClient((req) async {
    if (req.url.path == '/api/admin/designs/d1') {
      return jsonResponse({
        'design': {...row, ...detail}
      });
    }
    return jsonResponse({
      'items': [row],
      'total': 1,
      'page': 1,
      'limit': 20,
    });
  });
  await pumpAdmin(tester, client, const DesignsScreen());
  await tester.tap(find.text('Calm den'));
  await tester.pumpAndSettle();
}

void main() {
  dotenv.testLoad();

  testWidgets('design panel shows photo-private line, chips, rating and budget heading', (tester) async {
    await _open(tester, {
      'roomPhotoUrl': 'https://example.test/room.jpg',
      'dimensions': {'lengthM': 4.2, 'widthM': 3.6, 'heightM': 2.8},
      'budgetRm': 3000,
      'isFavourite': true,
      'rating': {
        'value': 'down',
        'reasons': ['over_budget'],
        'comment': 'Needs light'
      },
      'furniture': [
        {'name': 'Sofa', 'price': 'RM1,299', 'retailer': 'IKEA', 'bought': true, 'alternatives': []},
        {
          'name': 'Lamp',
          'price': 'RM392',
          'alternatives': [{}, {}]
        },
      ],
    });
    expect(find.text('Room photo: saved, only the owner can see it'), findsOneWidget);
    expect(find.text('4.2 × 3.6 × 2.8 m'), findsOneWidget);
    expect(find.text('Budget RM 3,000'), findsOneWidget);
    expect(find.text('Favourite'), findsOneWidget);
    expect(find.textContaining('Rated down'), findsOneWidget);
    expect(find.textContaining('Over my budget'), findsOneWidget);
    expect(find.text('Needs light'), findsOneWidget);
    expect(find.text('FURNITURE · RM 1,691 OF RM 3,000'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).color, ForgeColors.ink);
    expect(find.text('Bought'), findsOneWidget);
    expect(find.text('2 alternatives'), findsOneWidget);
  });

  testWidgets('design panel hides what is missing', (tester) async {
    await _open(tester, {
      'furniture': [
        {'name': 'Rug', 'price': 'See price'}
      ],
    });
    expect(find.textContaining('Room photo'), findsNothing);
    expect(find.textContaining('Budget'), findsNothing);
    expect(find.textContaining('Rated'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('FURNITURE'), findsOneWidget);
  });

  testWidgets('total-only heading has no bar, one alternative is singular, zero budget is no budget', (tester) async {
    await _open(tester, {
      'budgetRm': 0,
      'furniture': [
        {
          'name': 'Sofa',
          'price': 'RM1,299',
          'alternatives': [{}]
        },
      ],
    });
    expect(find.text('FURNITURE · RM 1,299'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.textContaining('Budget'), findsNothing);
    expect(find.text('1 alternative'), findsOneWidget);
  });

  testWidgets('over budget colours the bar', (tester) async {
    await _open(tester, {
      'budgetRm': 1000,
      'furniture': [
        {'name': 'Sofa', 'price': 'RM1,691'}
      ],
    });
    expect(find.text('FURNITURE · RM 1,691 OF RM 1,000'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).color, ForgeColors.clay);
  });

  test('sizeText', () {
    expect(sizeText({'lengthM': 4.2, 'widthM': 3.6, 'heightM': 2.8}), '4.2 × 3.6 × 2.8 m');
    expect(sizeText({'lengthM': 4.2}), '4.2 m');
    expect(sizeText(null), isNull);
    expect(sizeText({}), isNull);
  });
}
