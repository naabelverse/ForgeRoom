import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/services/app_info.dart';
import 'package:forgeroom/services/auth_service.dart';

void main() {
  test('appVersion matches pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    expect(line.split(':').last.trim(), appVersion);
  });
  test('authHeaders carries platform and version', () {
    final h = AuthService().authHeaders();
    expect(h['X-App-Version'], appVersion);
    expect(h['X-App-Platform'], isIn(['web', 'android', 'ios', 'unknown']));
  });
}
