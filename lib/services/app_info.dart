import 'package:flutter/foundation.dart';

/// Keep equal to `version:` in pubspec.yaml (checked by test/app_info_test.dart).
const String appVersion = '1.0.0+1';

String get appPlatform {
  if (kIsWeb) return 'web';
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      return 'android';
    case TargetPlatform.iOS:
      return 'ios';
    default:
      return 'unknown';
  }
}

Map<String, String> get appHeaders =>
    {'X-App-Platform': appPlatform, 'X-App-Version': appVersion};
