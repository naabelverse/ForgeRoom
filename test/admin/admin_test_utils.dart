import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/admin_api.dart';
import 'package:forgeroom/admin/admin_session.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

/// A UTF-8 JSON response, as Express sends it (`http.Response(String)` would
/// encode as Latin-1 and throw on characters like ★).
http.Response jsonResponse(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Pumps an admin screen on a laptop-sized view with a real [AdminApi] over
/// [client], then waits for its first load.
Future<void> pumpAdmin(WidgetTester tester, http.Client client, Widget screen) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final session = AdminSession(client: client);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: session),
      Provider(create: (_) => AdminApi(session, client: client)),
    ],
    child: MaterialApp(home: Scaffold(body: screen)),
  ));
  await tester.pumpAndSettle();
}
