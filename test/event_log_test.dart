import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:forgeroom/services/auth_service.dart';
import 'package:forgeroom/services/event_log.dart';

class _BadToString {
  @override
  String toString() => throw StateError('no');
}

void main() {
  dotenv.testLoad(); // AppConstants reads API_BASE_URL via dotenv
  tearDown(EventLog.reset);

  test('add before start only queues', () {
    EventLog.add('share_text', label: 'T', designId: 'd1');
    expect(EventLog.pending, [
      {'type': 'share_text', 'label': 'T', 'designId': 'd1'}
    ]);
  });

  test('queue is capped at 50', () {
    for (var i = 0; i < 80; i++) {
      EventLog.add('share_text');
    }
    expect(EventLog.pending.length, 50);
  });

  test('flush sends at most 20 per call and drops failed batches', () async {
    final sizes = <int>[];
    EventLog.post = (url, {headers, body}) async {
      sizes.add((jsonDecode(body as String)['events'] as List).length);
      return http.Response('{}', 500);
    };
    for (var i = 0; i < 25; i++) {
      EventLog.add('share_text');
    }
    EventLog.start(AuthService());
    await EventLog.flush();
    await EventLog.flush();
    expect(sizes, [20, 5]);
    expect(EventLog.pending, isEmpty);
  });

  test('a throwing sender never escapes', () async {
    EventLog.post = (url, {headers, body}) => throw Exception('offline');
    EventLog.add('pdf_download');
    EventLog.start(AuthService());
    await expectLater(EventLog.flush(), completes);
    expect(EventLog.pending, isEmpty);
  });

  test(
      'addError: first line, 200 chars, once a minute, 20 per session, '
      'survives a bad toString', () {
    var now = DateTime(2026, 12, 8);
    EventLog.clock = () => now;
    EventLog.addError(Exception('${'x' * 300}\nstack'));
    EventLog.addError(Exception('${'x' * 300}\nstack'));
    expect(EventLog.pending.length, 1);
    expect((EventLog.pending.first['label'] as String).length, 200);
    now = now.add(const Duration(minutes: 2));
    for (var i = 0; i < 30; i++) {
      EventLog.addError('e$i');
    }
    expect(EventLog.pending.length, 20);
    expect(() => EventLog.addError(_BadToString()), returnsNormally);
  });
}
