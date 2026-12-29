/// Build-time configuration. The API key is never hardcoded.
///
/// Run with:
///   flutter run --dart-define-from-file=env.json
/// or:
///   flutter run --dart-define=GEMINI_API_KEY=your_key
class AppConfig {
  const AppConfig({
    required this.geminiApiKey,
    required this.geminiModel,
    this.fallbackModel = 'gemini-flash-latest',
    this.geminiImageModel = 'gemini-nano-banana-2.1',
    this.pexelsApiKey = '',
    this.pixabayApiKey = '',
    this.youtubeApiKey = '',
  });

  factory AppConfig.fromEnvironment() => const AppConfig(
        geminiApiKey: String.fromEnvironment('GEMINI_API_KEY'),
        geminiModel: String.fromEnvironment(
          'GEMINI_MODEL',
          defaultValue: 'gemini-1.5-flash',
        ),
        fallbackModel: String.fromEnvironment(
          'GEMINI_FALLBACK_MODEL',
          defaultValue: 'gemini-flash-latest',
        ),
        geminiImageModel: String.fromEnvironment(
          'GEMINI_IMAGE_MODEL',
          defaultValue: 'gemini-nano-banana-2.1',
        ),
        pexelsApiKey: String.fromEnvironment('PEXELS_API_KEY'),
        pixabayApiKey: String.fromEnvironment('PIXABAY_API_KEY'),
        youtubeApiKey: String.fromEnvironment('YOUTUBE_API_KEY'),
      );

  final String geminiApiKey;
  final String geminiModel;
  final String fallbackModel;
  final String geminiImageModel;
  final String pexelsApiKey;
  final String pixabayApiKey;
  final String youtubeApiKey;

  bool get hasGeminiKey => geminiApiKey.isNotEmpty;
  bool get hasPexelsKey => pexelsApiKey.isNotEmpty;
  bool get hasPixabayKey => pixabayApiKey.isNotEmpty;
  bool get hasYoutubeKey => youtubeApiKey.isNotEmpty;
}
