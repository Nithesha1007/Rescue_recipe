import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../../core/config/app_config.dart';
import '../../../../core/utils/debug_logger.dart';
import '../../../recipes/domain/entities/recipe.dart';
import '../../../recipes/domain/entities/substitution.dart';
import '../../../settings/domain/entities/user_preferences.dart';
import '../utils/answer_quantity.dart';

class AskTheChef {
  final AppConfig _config;
  final http.Client _client;

  AskTheChef({
    required AppConfig config,
    http.Client? client,
  })  : _config = config,
        _client = client ?? http.Client();

  static const String _endpointUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/';

  Future<String> ask({
    required String query,
    required Recipe recipe,
    required int currentStepIndex,
    required GuideLanguage guideLanguage,
  }) async {
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) {
      return _emptyQueryResponse(guideLanguage);
    }

    // 1. Check local ingredient quantity questions
    if (_isQuantityQuery(clean)) {
      final ingredientName = _extractIngredientName(clean);
      final localAnswer = AnswerQuantity.answer(
        recipe: recipe,
        query: ingredientName.isNotEmpty ? ingredientName : clean,
      );
      return localAnswer;
    }

    // 2. Check local ingredient list questions
    if (_isIngredientsListQuery(clean)) {
      final items = recipe.ingredients.map((i) {
        final qty = i.quantity != null ? '${i.quantity} ' : '';
        final unit = i.unit != null ? '${i.unit} ' : '';
        return '$qty$unit${i.name}'.trim();
      }).join(', ');

      return switch (guideLanguage) {
        GuideLanguage.tamil => 'இந்த செய்முறைக்கு தேவையானவை: $items.',
        GuideLanguage.hindi => 'इस रेसिपी के लिए आवश्यक सामग्री: $items.',
        GuideLanguage.tanglish => 'Indha recipe-ku thevai: $items.',
        GuideLanguage.english => 'This recipe uses: $items.',
      };
    }

    // 3. Check local tip questions
    if (_isTipQuery(clean)) {
      final currentStep = recipe.steps.length > currentStepIndex
          ? recipe.steps[currentStepIndex]
          : null;
      if (currentStep?.tip != null && currentStep!.tip!.isNotEmpty) {
        return currentStep.tip!;
      }
      if (recipe.tips.isNotEmpty) {
        return recipe.tips.first;
      }
      return switch (guideLanguage) {
        GuideLanguage.tamil => 'மிதமான தீயில் சமைத்து நன்றாக கிளறவும்.',
        GuideLanguage.hindi => 'मध्यम आंच पर पकाएं और धीरे-धीरे चलाते रहें।',
        GuideLanguage.tanglish => 'Medium flame-la vachu nalla stir pannunga.',
        GuideLanguage.english => 'Keep the heat on medium and stir gently.',
      };
    }

    // 4. Check local substitution questions
    final sub = _findSubstitution(clean, recipe);
    if (sub != null) {
      return switch (guideLanguage) {
        GuideLanguage.tamil => '${sub.missingIngredient}-க்கு பதில் ${sub.substitute} பயன்படுத்தலாம். ${sub.note}',
        GuideLanguage.hindi => '${sub.missingIngredient} की जगह ${sub.substitute} का उपयोग करें। ${sub.note}',
        GuideLanguage.tanglish => '${sub.missingIngredient}-ku badhila ${sub.substitute} use pannalaam. ${sub.note}',
        GuideLanguage.english => 'You can substitute ${sub.substitute} for ${sub.missingIngredient}. ${sub.note}',
      };
    }

    // 5. Freeform AI response via Gemini
    if (!_config.hasGeminiKey) {
      return _offlineFallbackMessage(guideLanguage);
    }

    try {
      final currentStepText = recipe.steps.length > currentStepIndex
          ? recipe.steps[currentStepIndex].text
          : '';
      final ingredientsSummary = recipe.ingredients
          .map((i) => '${i.quantity ?? ""} ${i.unit ?? ""} ${i.name}'.trim())
          .join(', ');

      final languageDesc = switch (guideLanguage) {
        GuideLanguage.tamil => 'Tamil (in Tamil script தமிழ்)',
        GuideLanguage.hindi => 'Hindi (in Devanagari script हिंदी)',
        GuideLanguage.tanglish => 'Tanglish (Tamil spoken with English letters, conversational)',
        GuideLanguage.english => 'English',
      };

      final prompt = '''
You are an expert chef assistant answering a home cook while they are actively cooking.
Recipe: "${recipe.title}".
Current step (${currentStepIndex + 1}): "$currentStepText".
Available ingredients: $ingredientsSummary.
Question: "$query".

STRICT CONSTRAINTS:
1. Answer in MAXIMUM 2 short, direct sentences in $languageDesc.
2. Give clear, practical culinary advice.
3. Keep numbers in standard digits (e.g. 2, 5).
4. Never make safety guarantees or say food is guaranteed 100% safe.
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
          'temperature': 0.3,
          'maxOutputTokens': 150,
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
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode >= 200 && response.statusCode <= 299) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        final candidates = decoded['candidates'] as List<dynamic>?;
        if (candidates != null && candidates.isNotEmpty) {
          final content = candidates.first['content'] as Map<String, dynamic>?;
          final parts = content?['parts'] as List<dynamic>?;
          final text = parts?.first['text'] as String?;
          if (text != null && text.trim().isNotEmpty) {
            return text.trim();
          }
        }
      }
    } catch (e) {
      DebugLogger.ai('AskTheChef online query failed: $e');
    }

    return _offlineFallbackMessage(guideLanguage);
  }

  bool _isQuantityQuery(String clean) {
    return clean.contains('how much') ||
        clean.contains('how many') ||
        clean.contains('quantity') ||
        clean.contains('amount') ||
        clean.contains('evlo') ||
        clean.contains('evvalavu') ||
        clean.contains('எவ்வளவு') ||
        clean.contains('kitna') ||
        clean.contains('kitni') ||
        clean.contains('कितना') ||
        clean.contains('कितनी');
  }

  String _extractIngredientName(String clean) {
    return clean
        .replaceAll(RegExp(r'(how much|how many|quantity of|amount of|evlo|evvalavu|எவ்வளவு|kitna|kitni|कितना|कितनी|the|add|podanum|daalna)'), '')
        .trim();
  }

  bool _isIngredientsListQuery(String clean) {
    return clean.contains('ingredients') ||
        clean.contains('what do i need') ||
        clean.contains('list of ingredients') ||
        clean.contains('thevaiana') ||
        clean.contains('theva') ||
        clean.contains('பொருட்கள்') ||
        clean.contains('samagri') ||
        clean.contains('सामग्री');
  }

  bool _isTipQuery(String clean) {
    return clean.contains('tip') ||
        clean.contains('advice') ||
        clean.contains('yosana') ||
        clean.contains('குறிப்பு') ||
        clean.contains('sujhaav') ||
        clean.contains('सुझाव');
  }

  Substitution? _findSubstitution(String clean, Recipe recipe) {
    for (final s in recipe.substitutions) {
      if (clean.contains(s.missingIngredient.toLowerCase())) {
        return s;
      }
    }
    return null;
  }

  String _emptyQueryResponse(GuideLanguage lang) {
    return switch (lang) {
      GuideLanguage.tamil => 'செய்முறை அல்லது பொருட்கள் பற்றி என்னிடம் கேட்கலாம்.',
      GuideLanguage.hindi => 'आप मुझसे रेसिपी या सामग्री के बारे में पूछ सकते हैं।',
      GuideLanguage.tanglish => 'Recipe or ingredients pathi kekkalaam.',
      GuideLanguage.english => 'Ask me anything about this recipe or ingredients.',
    };
  }

  String _offlineFallbackMessage(GuideLanguage lang) {
    return switch (lang) {
      GuideLanguage.tamil => 'ஆஃப்லைன் பயன்முறையில் உள்ளேன். படிகள் மற்றும் பொருட்கள் பற்றி கேட்கலாம்.',
      GuideLanguage.hindi => 'मैं अभी ऑफ़लाइन हूँ। आप स्टेप्स और सामग्री के बारे में पूछ सकते हैं।',
      GuideLanguage.tanglish => 'Ippo offline-la irukken. Steps and ingredients pathi kekkalaam.',
      GuideLanguage.english => "I'm offline right now, but I can help with recipe steps, quantities, and timers!",
    };
  }
}
