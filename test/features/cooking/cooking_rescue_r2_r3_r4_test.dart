import 'package:flutter_test/flutter_test.dart';
import 'package:rescue_recipe/features/cooking/data/services/tts_service.dart';
import 'package:rescue_recipe/features/cooking/domain/entities/voice_command.dart';
import 'package:rescue_recipe/features/cooking/domain/services/tts_voice_manager.dart';
import 'package:rescue_recipe/features/cooking/domain/usecases/ask_the_chef.dart';
import 'package:rescue_recipe/features/cooking/domain/utils/command_parser.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/diet_tag.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/recipe.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/recipe_ingredient.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/recipe_step.dart';
import 'package:rescue_recipe/features/recipes/domain/entities/substitution.dart';
import 'package:rescue_recipe/features/recipes/domain/utils/recipe_query_parser.dart';
import 'package:rescue_recipe/features/settings/domain/entities/user_preferences.dart';
import 'package:rescue_recipe/core/config/app_config.dart';

class MockTtsService implements TtsService {
  String? currentLang;
  String? lastSpoken;

  @override
  String? get currentLanguage => currentLang;

  @override
  bool get isAvailable => true;

  @override
  String? get lastError => null;

  @override
  Future<void> init() async {}

  @override
  Future<void> speak(String text) async {
    lastSpoken = text;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> setLanguage(String language) async {
    currentLang = language;
  }

  @override
  Future<void> setSpeechRate(double rate) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setPitch(double pitch) async {}

  @override
  void setCompletionHandler(void Function() handler) {}

  @override
  void setErrorHandler(void Function(dynamic msg) handler) {}

  @override
  Future<bool> openVoiceSettings() async => true;
}

void main() {
  group('R2 - Cooking Mode & Language Tests', () {
    test('TTS locales match specifications', () {
      final manager = TtsVoiceManager();
      expect(manager.localeForGuideLanguage(GuideLanguage.tamil), 'ta-IN');
      expect(manager.localeForGuideLanguage(GuideLanguage.hindi), 'hi-IN');
      expect(manager.localeForGuideLanguage(GuideLanguage.tanglish), 'en-IN');
      expect(manager.localeForGuideLanguage(GuideLanguage.english), 'en-IN');
    });

    test('TtsService sets and tracks current language', () async {
      final tts = MockTtsService();
      await tts.setLanguage('ta-IN');
      expect(tts.currentLanguage, 'ta-IN');

      await tts.setLanguage('hi-IN');
      expect(tts.currentLanguage, 'hi-IN');
    });

    test('Multilingual command parser parses Tamil commands', () {
      expect(CommandParser.parse('அடுத்து'), isA<CommandNext>());
      expect(CommandParser.parse('முந்தைய'), isA<CommandPrevious>());
      expect(CommandParser.parse('திரும்ப சொல்லு'), isA<CommandRepeat>());
      expect(CommandParser.parse('நிறுத்து'), isA<CommandPause>());
      expect(CommandParser.parse('தொடரு', isPaused: true), isA<CommandResume>());
      expect(CommandParser.parse('டைமர் போடு 5 நிமிடம்'), isA<CommandStartTimer>());
      expect(CommandParser.parse('டைமர் நிறுத்து'), isA<CommandStopTimer>());
      expect(CommandParser.parse('தக்காளி எவ்வளவு'), isA<CommandAskQuantity>());
    });

    test('Multilingual command parser parses Hindi commands', () {
      expect(CommandParser.parse('अगला'), isA<CommandNext>());
      expect(CommandParser.parse('पिछला'), isA<CommandPrevious>());
      expect(CommandParser.parse('दोहराओ'), isA<CommandRepeat>());
      expect(CommandParser.parse('रुको'), isA<CommandPause>());
      expect(CommandParser.parse('शुरू करो', isPaused: true), isA<CommandResume>());
      expect(CommandParser.parse('टाइमर लगाओ 3 मिनट'), isA<CommandStartTimer>());
      expect(CommandParser.parse('टाइमर रोको'), isA<CommandStopTimer>());
      expect(CommandParser.parse('कितना नमक'), isA<CommandAskQuantity>());
    });

    test('Multilingual command parser parses Tanglish commands', () {
      expect(CommandParser.parse('aduthu'), isA<CommandNext>());
      expect(CommandParser.parse('pinnaadi'), isA<CommandPrevious>());
      expect(CommandParser.parse('repeat pannu'), isA<CommandRepeat>());
      expect(CommandParser.parse('pause pannu'), isA<CommandPause>());
      expect(CommandParser.parse('thodaru', isPaused: true), isA<CommandResume>());
      expect(CommandParser.parse('timer podu 2 mins'), isA<CommandStartTimer>());
      expect(CommandParser.parse('timer niruthu'), isA<CommandStopTimer>());
      expect(CommandParser.parse('uppu evlo'), isA<CommandAskQuantity>());
    });

    test('AskTheChef local query handles quantities and ingredients without network', () async {
      const config = AppConfig(geminiApiKey: '', geminiModel: 'gemini-1.5-flash');
      final chef = AskTheChef(config: config);

      const testRecipe = Recipe(
        id: 'test_1',
        title: 'Tomato Egg Scramble',
        minutes: 15,
        servings: 2,
        dietTags: <DietTag>{},
        difficulty: 'Easy',
        ingredients: [
          RecipeIngredient(name: 'tomato', quantity: 2, unit: 'pcs'),
          RecipeIngredient(name: 'egg', quantity: 3, unit: 'pcs'),
          RecipeIngredient(name: 'salt', quantity: 0.5, unit: 'tsp', isPantryStaple: true),
        ],
        steps: [
          RecipeStep(text: 'Dice 2 tomatoes and beat 3 eggs.', tip: 'Use ripe tomatoes.'),
          RecipeStep(text: 'Cook on medium flame for 5 minutes.'),
        ],
        substitutions: [
          Substitution(
            missingIngredient: 'egg',
            substitute: 'tofu',
            note: 'Crumble firm tofu for a vegan scramble.',
          ),
        ],
      );

      // Quantity question
      final qtyAnswer = await chef.ask(
        query: 'how much tomato',
        recipe: testRecipe,
        currentStepIndex: 0,
        guideLanguage: GuideLanguage.english,
      );
      expect(qtyAnswer.toLowerCase(), contains('tomato'));

      // Ingredients list question
      final listAnswer = await chef.ask(
        query: 'what are the ingredients',
        recipe: testRecipe,
        currentStepIndex: 0,
        guideLanguage: GuideLanguage.english,
      );
      expect(listAnswer.toLowerCase(), contains('tomato'));
      expect(listAnswer.toLowerCase(), contains('egg'));

      // Tip question
      final tipAnswer = await chef.ask(
        query: 'any tip',
        recipe: testRecipe,
        currentStepIndex: 0,
        guideLanguage: GuideLanguage.english,
      );
      expect(tipAnswer, 'Use ripe tomatoes.');

      // Substitution question
      final subAnswer = await chef.ask(
        query: 'can i replace egg',
        recipe: testRecipe,
        currentStepIndex: 0,
        guideLanguage: GuideLanguage.english,
      );
      expect(subAnswer.toLowerCase(), contains('tofu'));

      // Freeform question with no key returns friendly offline line
      final freeformAnswer = await chef.ask(
        query: 'what is the best pan to use?',
        recipe: testRecipe,
        currentStepIndex: 0,
        guideLanguage: GuideLanguage.english,
      );
      expect(freeformAnswer, contains('offline'));
    });
  });

  group('R3 - Recipe Query Parser Tests', () {
    test('RecipeQueryParser parses time, diet, and exclude filters', () {
      final parsed = RecipeQueryParser.parse('quick vegetarian dinner under 20 minutes without onion');
      expect(parsed.maxMinutes, 20);
      expect(parsed.diet, DietTag.vegetarian);
      expect(parsed.excludeIngredient, 'onion');
    });

    test('RecipeQueryParser reset phrase resets filters', () {
      final parsed = RecipeQueryParser.parse('clear all filters');
      expect(parsed.reset, isTrue);
    });
  });
}
