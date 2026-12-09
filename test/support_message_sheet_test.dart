import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/providers/auth_notifier.dart';
import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/widgets/support_sheets.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

/// Opens Help & support, then its Send us a message sheet, and types [text].
Future<void> openMessageSheet(WidgetTester tester, String text) async {
  await tester.pumpWidget(ChangeNotifierProvider(
    create: (_) => AuthNotifier(AuthService()),
    child: MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (c) => TextButton(onPressed: () => showHelpSupportSheet(c), child: const Text('open')),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  // The FAQ list builds lazily, so scroll the button into existence first.
  await tester.scrollUntilVisible(find.text('Send us a message'), 200, scrollable: find.byType(Scrollable).last);
  await tester.tap(find.text('Send us a message'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
}

void main() {
  dotenv.testLoad();

  testWidgets('sending a message closes both sheets so the snackbar is visible', (tester) async {
    final sent = <String>[];
    final backend = MockClient((req) async {
      sent.add('${req.method} ${req.url.path} ${req.body}');
      return http.Response('{"ok":true}', 201);
    });

    await http.runWithClient(() async {
      await openMessageSheet(tester, '  Render failed  ');
      await tester.tap(find.text('Bug'));
      await tester.pump();
      await tester.tap(find.text('Send message'));
      await tester.pumpAndSettle();
    }, () => backend);

    expect(sent, ['POST /api/support {"topic":"bug","message":"Render failed"}']);
    expect(find.text('Help & support'), findsNothing); // both sheets closed
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Message sent. We\'ll reply by email.'), findsOneWidget);
  });

  testWidgets('a failed send keeps the sheet open and shows the error inline', (tester) async {
    final backend =
        MockClient((_) async => http.Response('{"error":"Too many messages. Please try again in an hour."}', 429));

    await http.runWithClient(() async {
      await openMessageSheet(tester, 'hi');
      await tester.tap(find.text('Send message'));
      await tester.pumpAndSettle();
    }, () => backend);

    expect(find.text('Too many messages. Please try again in an hour.'), findsOneWidget);
    expect(find.text('Send message'), findsOneWidget); // still on the message sheet
  });

  testWidgets('a refund request opens on Payment with the order filled in and sends topic payment', (tester) async {
    final sent = <String>[];
    final backend = MockClient((req) async {
      sent.add(req.body);
      return http.Response('{"ok":true}', 201);
    });
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => AuthNotifier(AuthService()),
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => showSupportMessageSheet(c, topic: 'payment', message: 'Refund request for order FR1: '),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Payment'), findsOneWidget);
    expect(find.text('Refund request for order FR1: '), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Refund request for order FR1: charged twice');
    await http.runWithClient(() async {
      await tester.tap(find.text('Send message'));
      await tester.pumpAndSettle();
    }, () => backend);
    expect(sent, ['{"topic":"payment","message":"Refund request for order FR1: charged twice"}']);
    expect(find.text('open'), findsOneWidget); // the page under the sheet stays
  });
}

