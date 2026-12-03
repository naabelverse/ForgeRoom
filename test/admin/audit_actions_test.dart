import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forgeroom/admin/screens/activity_screen.dart';

/// Every action the backend audits needs a readable label, or the Activity log
/// shows the raw key (e.g. "user.grant_pro") and the filter can't pick it.
void main() {
  test('every backend audit action has a label', () {
    final written = <String>{};
    for (final f in Directory('backend/routes').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.js')) continue;
      for (final line in f.readAsLinesSync().where((l) => l.contains('audit(req,'))) {
        written.addAll(RegExp(r"'([a-z]+\.[a-z_]+)'").allMatches(line).map((m) => m[1]!));
      }
    }
    expect(written, contains('user.grant_pro')); // the scan itself works
    expect(written.difference(auditActions.keys.toSet()), isEmpty);
  });
}
