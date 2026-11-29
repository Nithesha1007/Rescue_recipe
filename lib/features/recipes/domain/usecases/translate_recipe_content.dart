import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import '../../../../core/config/app_config.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/debug_logger.dart';
import '../../../settings/domain/entities/user_preferences.dart';
import '../entities/recipe.dart';
import '../entities/recipe_step.dart';
import '../entities/substitution.dart';

class TranslatedRecipeContent {
  const TranslatedRecipeContent({
    required this.title,
    this.description,
    required this.steps,
    this.tips = const [],
    this.substitutions = const [],
  });

  final String title;
  final String? description;
  final List<RecipeStep> steps;
  final List<String> tips;
  final List<Substitution> substitutions;

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'steps': steps
            .map((s) => {
                  'text': s.text,
                  'minutes': s.minutes,
                  'tip': s.tip,
                })
            .toList(),
        'tips': tips,
        'substitutions': substitutions
            .map((s) => {
                  'missingIngredient': s.missingIngredient,
                  'substitute': s.substitute,
                  'note': s.note,
                })
            .toList(),
      };

  factory TranslatedRecipeContent.fromJson(Map<String, dynamic> json) {
    return TranslatedRecipeContent(
      title: json['title'] as String? ?? '',
      description: json['description'] as String?,
      steps: (json['steps'] as List<dynamic>?)
              ?.map((item) => RecipeStep(
                    text: item['text'] as String? ?? '',
                    minutes: (item['minutes'] as num?)?.toInt(),
                    tip: item['tip'] as String?,
                  ))
              .toList() ??
          const [],
      tips: (json['tips'] as List<dynamic>?)?.map((t) => t as String).toList() ??
          const [],
      substitutions: (json['substitutions'] as List<dynamic>?)
              ?.map((item) => Substitution(
                    missingIngredient: item['missingIngredient'] as String? ?? '',
                    substitute: item['substitute'] as String? ?? '',
                    note: item['note'] as String? ?? '',
                  ))
              .toList() ??
          const [],
    );
  }
}

class TranslateRecipeContent {
  TranslateRecipeContent({
    required AppConfig config,
    required http.Client client,
  })  : _config = config,
        _client = client;

  final AppConfig _config;
  final http.Client _client;

  // In-memory cache
  final Map<String, TranslatedRecipeContent> _translationCache = {};
  // Cached asset files
  final Map<GuideLanguage, Map<String, dynamic>> _offlineAssetBundles = {};

  static const String _boxName = 'recipe_translations_box';
  static const String _endpointUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/';

  Future<Box<dynamic>> _getBox() async {
    if (Hive.isBoxOpen(_boxName)) {
      return Hive.box<dynamic>(_boxName);
    }
    return Hive.openBox<dynamic>(_boxName);
  }

  Future<Recipe> execute({
    required Recipe recipe,
    required GuideLanguage targetLanguage,
  }) async {
    // English is the default baseline
    if (targetLanguage == GuideLanguage.english) {
      return recipe;
    }

    final cacheKey = '${recipe.id}_${targetLanguage.name}';

    // 1. Memory cache check
    if (_translationCache.containsKey(cacheKey)) {
      final cached = _translationCache[cacheKey]!;
      return _applyTranslation(recipe, cached);
    }

    // 2. Persistent Hive cache check
    try {
      final box = await _getBox();
      final storedJson = box.get(cacheKey) as String?;
      if (storedJson != null) {
        final decoded = jsonDecode(storedJson) as Map<String, dynamic>;
        final cached = TranslatedRecipeContent.fromJson(decoded);
        _translationCache[cacheKey] = cached;
        return _applyTranslation(recipe, cached);
      }
    } catch (_) {}

    // 3. Bundled offline translations asset check (assets/i18n/recipes_*.json)
    final offlineBundle = await _loadOfflineAsset(targetLanguage);
    if (offlineBundle != null && offlineBundle.containsKey(recipe.id)) {
      final jsonEntry = offlineBundle[recipe.id] as Map<String, dynamic>;
      final bundled = TranslatedRecipeContent.fromJson(jsonEntry);
      _translationCache[cacheKey] = bundled;
      _saveToHive(cacheKey, bundled);
      return _applyTranslation(recipe, bundled);
    }

    // 4. Gemini translation (online)
    if (!_config.hasGeminiKey) {
      DebugLogger.ai('No Gemini key for translation; falling back to English');
      return recipe;
    }

    try {
      final translated = await _callGeminiTranslation(recipe, targetLanguage);
      if (_validateTranslation(recipe, translated)) {
        _translationCache[cacheKey] = translated;
        _saveToHive(cacheKey, translated);
        return _applyTranslation(recipe, translated);
      } else {
        DebugLogger.ai('Translation validation failed; falling back to English');
        return recipe;
      }
    } catch (e) {
      DebugLogger.ai('Translation request failed: $e. Falling back to English');
      return recipe;
    }
  }

  Future<void> _saveToHive(String key, TranslatedRecipeContent content) async {
    try {
      final box = await _getBox();
      await box.put(key, jsonEncode(content.toJson()));
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _loadOfflineAsset(GuideLanguage targetLanguage) async {
    if (_offlineAssetBundles.containsKey(targetLanguage)) {
      return _offlineAssetBundles[targetLanguage];
    }

    final assetPath = switch (targetLanguage) {
      GuideLanguage.tamil => 'assets/i18n/recipes_ta.json',
      GuideLanguage.hindi => 'assets/i18n/recipes_hi.json',
      GuideLanguage.tanglish => 'assets/i18n/recipes_tanglish.json',
      GuideLanguage.english => null,
    };

    if (assetPath == null) return null;

    try {
      final jsonString = await rootBundle.loadString(assetPath);
      final dynamic parsed = jsonDecode(jsonString);
      if (parsed is Map<String, dynamic>) {
        _offlineAssetBundles[targetLanguage] = parsed;
        return parsed;
      }
    } catch (e) {
      DebugLogger.ai('Could not load offline asset $assetPath: $e');
    }
    return null;
  }

  Recipe _applyTranslation(Recipe original, TranslatedRecipeContent translated) {
    return original.copyWith(
      title: translated.title.isNotEmpty ? translated.title : original.title,
      aiReason: translated.description ?? original.aiReason,
      steps: translated.steps.isNotEmpty ? translated.steps : original.steps,
      tips: translated.tips.isNotEmpty ? translated.tips : original.tips,
      substitutions: translated.substitutions.isNotEmpty
          ? translated.substitutions
          : original.substitutions,
    );
  }

  bool _validateTranslation(Recipe original, TranslatedRecipeContent translated) {
    // 1. Length checks
    if (translated.steps.length != original.steps.length) {
      DebugLogger.ai(
        'Step count mismatch: expected ${original.steps.length}, got ${translated.steps.length}',
      );
      return false;
    }

    // 2. Digit preservation: every digit sequence in original steps should appear in translated steps
    final digitPattern = RegExp(r'\d+');
    for (int i = 0; i < original.steps.length; i++) {
      final origDigits = digitPattern
          .allMatches(original.steps[i].text)
          .map((m) => m.group(0)!)
          .toSet();
      final transDigits = digitPattern
          .allMatches(translated.steps[i].text)
          .map((m) => m.group(0)!)
          .toSet();

      for (final d in origDigits) {
        if (!transDigits.contains(d)) {
          DebugLogger.ai('Digit $d missing in translated step $i');
          return false;
        }
      }
    }

    // 3. Safety/freshness claims: reject translations containing misleading freshness claims
    final forbiddenPhrases = [
      'guaranteed fresh',
      'guaranteed safe',
      '100% safe',
      'நிச்சயம் கெடாது',
      'முற்றிலும் பாதுகாப்பானது',
      'सुरक्षित होने की गारंटी',
      'पूरी तरह सुरक्षित',
    ];

    for (final step in translated.steps) {
      for (final phrase in forbiddenPhrases) {
        if (step.text.toLowerCase().contains(phrase.toLowerCase())) {
          DebugLogger.ai('Forbidden freshness claim found: "$phrase"');
          return false;
        }
      }
    }

    return true;
  }

  Future<TranslatedRecipeContent> _callGeminiTranslation(
    Recipe recipe,
    GuideLanguage targetLanguage,
  ) async {
    final languageName = switch (targetLanguage) {
      GuideLanguage.tamil => 'Tamil (in Tamil script தமிழ்)',
      GuideLanguage.hindi => 'Hindi (in Devanagari script हिंदी)',
      GuideLanguage.tanglish => 'Tanglish (Tamil spoken in Latin/English script, e.g. "Ippo thakkaaliya nalla dice pannunga")',
      GuideLanguage.english => 'English',
    };

    final prompt = '''
You are a cooking translation engine.
Translate the following recipe content into $languageName.
CRITICAL RULES:
1. Preserve every numerical digit sequence exactly (e.g. "2", "100", "0.5") in each corresponding step.
2. Units and quantities stay exactly as in English.
3. Keep step count exactly the same (${recipe.steps.length} steps).
4. Do NOT use words claiming food freshness or guarantee of safety.
5. Return JSON object adhering strictly to the schema:
{
  "title": "Translated Title",
  "description": "Translated Description",
  "steps": [
    {"text": "Translated step sentence", "tip": "optional translated tip"}
  ],
  "tips": ["translated tip"]
}

Original Recipe:
${jsonEncode({
      'title': recipe.title,
      'description': recipe.aiReason,
      'steps': recipe.steps.map((s) => {'text': s.text, 'tip': s.tip}).toList(),
      'tips': recipe.tips,
    })}
''';

    final requestBody = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': prompt}
          ]
        }
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'temperature': 0.2,
      }
    };

    final primaryModel = _config.geminiModel;
    final url = Uri.parse('$_endpointUrl$primaryModel:generateContent');
    final response = await _client.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': _config.geminiApiKey,
      },
      body: jsonEncode(requestBody),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode < 200 || response.statusCode > 299) {
      throw UnexpectedFailure('Gemini translation failed: ${response.statusCode}');
    }

    final Map<String, dynamic> body = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = body['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw const ParsingFailure('Empty candidate list in translation response.');
    }

    final content = candidates.first['content'] as Map<String, dynamic>?;
    final parts = content?['parts'] as List<dynamic>?;
    final text = parts?.first['text'] as String?;
    if (text == null || text.trim().isEmpty) {
      throw const ParsingFailure('Empty text in translation response.');
    }

    final decoded = jsonDecode(text) as Map<String, dynamic>;
    return TranslatedRecipeContent.fromJson(decoded);
  }
}
