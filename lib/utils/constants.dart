import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  AppConstants._();

  static String get apiBaseUrl =>
      dotenv.maybeGet('API_BASE_URL') ?? 'http://10.0.2.2:3000';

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