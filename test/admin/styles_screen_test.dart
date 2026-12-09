import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/styles_screen.dart';
import 'package:forgeroom/utils/style_catalog.dart';
import 'package:http/testing.dart';

import 'admin_test_utils.dart';

void main() {
  dotenv.testLoad();

  Map<String, dynamic> row(String name, int designs, [int up = 0, int down = 0]) =>
      {'name': name, 'designs': designs, 'up': up, 'down': down};

  /// All 21 styles; Coastal has the most designs, Japandi the most likes.
  Map<String, dynamic> body({List<String> hidden = const [], int japandiUp = 4}) => {
        'styles': [
          for (final (i, n) in StyleCatalog.all.indexed)
            n == 'Coastal / Hamptons'
                ? row(n, 30, 1, 3)
                : n == 'Japandi'
                    ? row(n, 20, japandiUp, 1)
                    : row(n, i % 5),
        ],
        'hidden': hidden,
      };

  test('likedPercent', () {
    expect(likedPercent(2, 1), 67);
    expect(likedPercent(0, 0), isNull);
  });

  test('mostUsed and likedExtremes', () {
    expect(mostUsed([row('A', 0), row('B', 0)]), isNull);
    expect(mostUsed([row('A', 2), row('B', 5), row('C', 5)]), 'B');
    expect(likedExtremes([row('A', 1, 1, 0)]), (null, null));
    expect(likedExtremes([row('A', 1, 1, 0), row('B', 1, 3, 1), row('C', 1, 1, 3), row('D', 1, 3, 1)]), ('B', 'C'));
  });

  testWidgets('tiles show hidden names, best and least liked', (tester) async {
    final client = MockClient((_) async => jsonResponse(body(hidden: ['Rustic', 'Tropical'])));
    await pumpAdmin(tester, client, const StylesScreen());
    expect(find.text('19 / 21'), findsOneWidget);
    expect(find.text('Rustic, Tropical'), findsOneWidget);
    expect(find.text('Coastal / Hamptons'), findsWidgets);
    expect(find.text('80% liked'), findsOneWidget); // Japandi 4 / 5
    expect(find.text('25% liked'), findsOneWidget); // Coastal 1 / 4
    expect(find.text('Counts are from saved designs. Deleted designs are not counted.'), findsOneWidget);
    expect(find.byTooltip('Next page'), findsNothing); // was a "1–21 of 21" pager
  });

  testWidgets('tiles say All shown and Not enough ratings yet', (tester) async {
    final plain = {
      'styles': [for (final n in StyleCatalog.all) row(n, 0)],
      'hidden': <String>[]
    };
    await pumpAdmin(tester, MockClient((_) async => jsonResponse(plain)), const StylesScreen());
    expect(find.text('All shown'), findsOneWidget);
    expect(find.text('Not enough ratings yet'), findsNWidgets(2));
  });

  testWidgets('sorted by designs, and the Style header sorts A-Z', (tester) async {
    await pumpAdmin(tester, MockClient((_) async => jsonResponse(body())), const StylesScreen());
    double y(String n) => tester.getTopLeft(find.byKey(Key('row-$n'))).dy;
    expect(y('Coastal / Hamptons'), lessThan(y('Japandi')));
    expect(y('Japandi'), lessThan(y('Modern')));
    await tester.tap(find.text('STYLE'));
    await tester.pumpAndSettle();
    final names = [...StyleCatalog.all]..sort();
    expect(y(names.first), lessThan(y(names[1])));
  });

  testWidgets('Liked sorts highest first and puts unrated rows last', (tester) async {
    await pumpAdmin(tester, MockClient((_) async => jsonResponse(body())), const StylesScreen());
    double y(String n) => tester.getTopLeft(find.byKey(Key('row-$n'))).dy;
    await tester.tap(find.text('LIKED'));
    await tester.pumpAndSettle();
    expect(y('Japandi'), lessThan(y('Coastal / Hamptons')));
    expect(y('Coastal / Hamptons'), lessThan(y('Modern')));
  });

  testWidgets('hide asks first, then sends the encoded PATCH', (tester) async {
    final calls = <String>[];
    final client = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      return jsonResponse(req.method == 'PATCH' ? body(hidden: ['Coastal / Hamptons']) : body());
    });
    await pumpAdmin(tester, client, const StylesScreen());
    await tester.tap(find.byKey(const Key('toggle-Coastal / Hamptons')));
    await tester.pumpAndSettle();
    expect(find.text('Hide Coastal / Hamptons from users?'), findsOneWidget);
    expect(
        find.text('It goes away from Explore, the style picker, the Surprise wheel and Home. '
            'Designs already made with Coastal / Hamptons keep it and can still be edited. '
            'Users with Coastal / Hamptons as their default style pick a style themselves instead.'),
        findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls.where((c) => c.startsWith('PATCH')), isEmpty);

    await tester.tap(find.byKey(const Key('toggle-Coastal / Hamptons')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide').last);
    await tester.pumpAndSettle();
    expect(calls, contains('PATCH /api/admin/styles/Coastal%20%2F%20Hamptons ${jsonEncode({'hidden': true})}'));
    expect(find.text('Hidden · Show'), findsOneWidget);
    expect(find.text('20 / 21'), findsOneWidget);
  });

  testWidgets('show needs no dialog', (tester) async {
    final calls = <String>[];
    final hiddenClient = MockClient((req) async {
      calls.add('${req.method} ${req.url.path} ${req.body}');
      return jsonResponse(body(hidden: req.method == 'GET' ? ['Coastal / Hamptons'] : []));
    });
    await pumpAdmin(tester, hiddenClient, const StylesScreen());
    await tester.tap(find.text('Hidden · Show'));
    await tester.pumpAndSettle();
    expect(calls, contains('PATCH /api/admin/styles/Coastal%20%2F%20Hamptons ${jsonEncode({'hidden': false})}'));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Hidden · Show'), findsNothing);
  });

  testWidgets('a 409 shows the server message and nothing changes', (tester) async {
    final client = MockClient((req) async => req.method == 'PATCH'
        ? jsonResponse({'error': 'At least one style must stay shown'}, 409)
        : jsonResponse(body()));
    await pumpAdmin(tester, client, const StylesScreen());
    await tester.tap(find.byKey(const Key('toggle-Japandi')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide').last);
    await tester.pumpAndSettle();
    expect(find.text('At least one style must stay shown'), findsOneWidget);
    expect(find.text('Hidden · Show'), findsNothing);
  });

  // Finding BK: each 44x32 thumbnail loaded the 1200 px Explore photo, so on a cold browser they stayed blank.
  testWidgets('thumbnails ask Unsplash for a small image', (tester) async {
    await pumpAdmin(tester, MockClient((_) async => jsonResponse(body())), const StylesScreen());
    final urls = tester.widgetList<Image>(find.byType(Image)).map((i) => i.image).whereType<NetworkImage>().map((n) => n.url).toList();
    final unsplash = urls.where((u) => u.contains('images.unsplash.com')).toList();
    expect(unsplash, isNotEmpty);
    for (final u in unsplash) {
      expect(u, contains('w=160'));
    }
  });
}
