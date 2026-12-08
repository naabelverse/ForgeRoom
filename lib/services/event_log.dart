import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/constants.dart';
import 'auth_service.dart';

/// Fire-and-forget app activity log. Never throws into the UI; a failed send
/// drops that batch (no retry storage).
class EventLog {
  static const _maxQueue = 50;
  static const _maxBatch = 20;
  static const _flushAt = 10;
  static const _maxErrors = 20;

  static final List<Map<String, dynamic>> _queue = [];
  static final Map<String, DateTime> _errorSeen = {};
  static int _errorCount = 0;
  static AuthService? _auth;
  static Timer? _timer;

  @visibleForTesting
  static Future<http.Response> Function(Uri url,
      {Map<String, String>? headers, Object? body}) post = http.post;

  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  @visibleForTesting
  static List<Map<String, dynamic>> get pending => _queue;

  @visibleForTesting
  static void reset() {
    _queue.clear();
    _errorSeen.clear();
    _errorCount = 0;
    _auth = null;
    _timer?.cancel();
    _timer = null;
    post = http.post;
    clock = DateTime.now;
  }

  static void start(AuthService auth) => _auth = auth;

  static void add(String type, {String? label, String? designId}) {
    try {
      if (_queue.length >= _maxQueue) return;
      _queue.add({
        'type': type,
        if (label != null) 'label': label,
        if (designId != null) 'designId': designId,
      });
      if (_auth == null) return;
      if (_queue.length >= _flushAt) {
        unawaited(flush());
      } else {
        _timer ??= Timer(const Duration(seconds: 10), () => unawaited(flush()));
      }
    } catch (_) {}
  }

  static void addError(Object error) {
    try {
      var label = error.toString().split('\n').first;
      if (label.length > 200) label = label.substring(0, 200);
      final now = clock();
      final last = _errorSeen[label];
      if (_errorCount >= _maxErrors ||
          (last != null && now.difference(last) < const Duration(minutes: 1))) {
        return;
      }
      _errorSeen[label] = now;
      _errorCount++;
      add('app_error', label: label);
    } catch (_) {}
  }

  static Future<void> flush() async {
    try {
      _timer?.cancel();
      _timer = null;
      final auth = _auth;
      if (auth == null || _queue.isEmpty) return;
      final n = _queue.length < _maxBatch ? _queue.length : _maxBatch;
      final batch = List<Map<String, dynamic>>.of(_queue.sublist(0, n));
      _queue.removeRange(0, n);
      await post(
        Uri.parse('${AppConstants.apiBaseUrl}/api/events'),
        headers: auth.authHeaders(),
        body: jsonEncode({'events': batch}),
      );
    } catch (_) {}
  }
}
