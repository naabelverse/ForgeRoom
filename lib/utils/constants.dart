import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  AppConstants._();

  /// Base URL of the backend API.
  ///
  /// Resolution order (first match wins):
  ///   1. --dart-define=API_BASE_URL=...   (compile-time override)
  ///   2. API_BASE_URL in .env             (runtime override)
  ///   3. Platform default:
  ///        Android emulator        -> http://10.0.2.2:3000 (host loopback alias)
  ///        web / desktop / iOS sim -> http://localhost:3000
  ///
  /// Leave API_BASE_URL unset in .env to get automatic web/Android switching.
  static String get apiBaseUrl {
    const fromDefine = String.fromEnvironment('API_BASE_URL');
    if (fromDefine.isNotEmpty) return fromDefine;

    final fromEnv = dotenv.maybeGet('API_BASE_URL');
    if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;

    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return isAndroid ? 'http://10.0.2.2:3000' : 'http://localhost:3000';
  }

  static String get openAiApiKey => dotenv.maybeGet('OPENAI_API_KEY') ?? '';
  static String get anthropicApiKey => dotenv.maybeGet('ANTHROPIC_API_KEY') ?? '';
  static String get zylaApiKey => dotenv.maybeGet('ZYLA_API_KEY') ?? '';
  static String get apifyToken => dotenv.maybeGet('APIFY_TOKEN') ?? '';

  static const String vlmModel = 'gpt-4o';
  static const String llmModel = 'claude-sonnet-4-6';
  static const String imageModel = 'gpt-image-1';

  static const List<String> designStyles = [
    'Minimalist',
    'Scandinavian',
    'Industrial',
    'Tropical',
    'Modern',
    'Japandi',
  ];

  static const List<String> roomTypes = [
    'Bedroom',
    'Living Room',
    'Studio Apartment',
    'Home Office',
    'Dining Room',
    'Kitchen',
  ];
}