import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/widgets/support_sheets.dart';
import 'package:provider/provider.dart';

void main() {
  dotenv.testLoad(); // AppConstants reads API_BASE_URL via dotenv

  testWidgets('Send is disabled until a star is picked, then posts the rating',
      (tester) async {
    Map<String, dynamic>? sent;
    final backend = MockClient((req) async {
      sent = jsonDecode(req.body);
      return http.Response('{"ok":true}', 201);
    });

    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AuthNotifier(AuthService()),
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showRateAppSheet(ctx),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send rating'));
    await tester.pump();
    expect(sent, isNull, reason: 'no star picked yet');

    await tester.tap(find.byTooltip('4 stars'));
    await tester.enterText(find.byType(TextField), '  Love it  ');
    await http.runWithClient(() async {
      await tester.tap(find.text('Send rating'));
      await tester.pumpAndSettle();
    }, () => backend);

    expect(sent, {'rating': 4, 'comment': 'Love it'});
    expect(find.text('Thanks for rating ForgeRoom!'), findsOneWidget);
  });
}
