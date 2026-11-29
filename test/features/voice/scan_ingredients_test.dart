import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rescue_recipe/core/config/app_config.dart';
import 'package:rescue_recipe/core/di/injection.dart';
import 'package:rescue_recipe/core/error/failures.dart';
import 'package:rescue_recipe/core/theme/app_theme.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/add_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/delete_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/get_active_ingredients.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_discarded.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/mark_ingredient_used.dart';
import 'package:rescue_recipe/features/ingredients/domain/usecases/update_ingredient.dart';
import 'package:rescue_recipe/features/ingredients/presentation/cubit/inventory_cubit.dart';
import 'package:rescue_recipe/features/voice/data/datasources/gemini_remote_datasource.dart';
import 'package:rescue_recipe/features/voice/presentation/widgets/scan_ingredients_sheet.dart';

import '../ingredients/inventory_cubit_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Scan Vision JSON Validation & Logic', () {
    const config = AppConfig(
      geminiApiKey: 'test-key',
      geminiModel: 'gemini-1.5-flash',
    );

    test('Parses strict JSON schema with category, confidence, and normalization', () async {
      final fakeResponse = {
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'text': jsonEncode({
                    'items': [
                      {
                        'name': 'tomatoes',
                        'category': 'vegetable',
                        'quantity': 2,
                        'unit': 'pcs',
                        'confidence': 0.95,
                      },
                      {
                        'name': 'Apples',
                        'category': 'fruit',
                        'quantity': 3,
                        'unit': 'pcs',
                        'confidence': 0.88,
                      },
                      {
                        'name': 'chicken breast',
                        'category': 'meat',
                        'quantity': 500,
                        'unit': 'g',
                        'confidence': 0.90,
                      },
                      {
                        'name': 'milk',
                        'category': 'dairy',
                        'quantity': 1,
                        'unit': 'l',
                        'confidence': 0.85,
                      },
                      {
                        'name': 'basmati rice',
                        'category': 'grain',
                        'quantity': 1,
                        'unit': 'kg',
                        'confidence': 0.80,
                      },
                      {
                        'name': 'fuzzy shadow',
                        'category': 'other',
                        'quantity': null,
                        'unit': null,
                        'confidence': 0.25, // Below 0.4 confidence threshold -> must be dropped
                      },
                    ]
                  })
                }
              ]
            }
          }
        ]
      };

      final client = MockClient((request) async {
        return http.Response(jsonEncode(fakeResponse), 200);
      });

      final ds = GeminiRemoteDataSourceImpl(config: config, client: client);
      final results = await ds.extractFromImage(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        mimeType: 'image/jpeg',
      );

      // Low confidence item was dropped
      expect(results.length, 5);

      // Normalized canonical names
      expect(results[0].name, 'tomato');
      expect(results[0].categoryGroup, 'Vegetables');
      expect(results[0].confidence, 0.95);

      expect(results[1].name, 'apple');
      expect(results[1].categoryGroup, 'Fruits');

      expect(results[2].categoryGroup, 'Meat and Fish');
      expect(results[3].categoryGroup, 'Dairy');
      expect(results[4].categoryGroup, 'Grains');
    });

    test('De-duplicates items with same canonical name', () async {
      final fakeResponse = {
        'candidates': [
          {
            'content': {
              'parts': [
                {
                  'text': jsonEncode({
                    'items': [
                      {
                        'name': 'tomato',
                        'category': 'vegetable',
                        'quantity': 2,
                        'unit': 'pcs',
                        'confidence': 0.8,
                      },
                      {
                        'name': 'tomatoes', // Resolves to tomato
                        'category': 'vegetable',
                        'quantity': 3,
                        'unit': 'pcs',
                        'confidence': 0.9,
                      },
                    ]
                  })
                }
              ]
            }
          }
        ]
      };

      final client = MockClient((request) async {
        return http.Response(jsonEncode(fakeResponse), 200);
      });

      final ds = GeminiRemoteDataSourceImpl(config: config, client: client);
      final results = await ds.extractFromImage(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        mimeType: 'image/jpeg',
      );

      expect(results.length, 1);
      expect(results.first.name, 'tomato');
      expect(results.first.quantity, 5.0); // 2 + 3 combined
    });

    test('Throws AuthFailure when API key is missing', () async {
      const noKeyConfig = AppConfig(
        geminiApiKey: '',
        geminiModel: 'gemini-1.5-flash',
      );
      final client = MockClient((_) async => http.Response('{}', 200));
      final ds = GeminiRemoteDataSourceImpl(config: noKeyConfig, client: client);

      expect(
        () => ds.extractFromImage(imageBytes: Uint8List(1), mimeType: 'image/jpeg'),
        throwsA(isA<AuthFailure>()),
      );
    });

    test('Throws RateLimitFailure on HTTP 429', () async {
      final client = MockClient((_) async => http.Response('{"error": "rate limit"}', 429));
      final ds = GeminiRemoteDataSourceImpl(config: config, client: client);

      expect(
        () => ds.extractFromImage(imageBytes: Uint8List(1), mimeType: 'image/jpeg'),
        throwsA(isA<RateLimitFailure>()),
      );
    });
  });

  group('ScanIngredientsSheet UI Tests', () {
    late FakeIngredientRepository fakeRepo;
    late InventoryCubit inventoryCubit;

    setUp(() {
      fakeRepo = FakeIngredientRepository();
      inventoryCubit = InventoryCubit(
        getActiveIngredients: GetActiveIngredients(fakeRepo),
        addIngredient: AddIngredient(fakeRepo),
        addIngredients: AddIngredients(fakeRepo),
        updateIngredient: UpdateIngredient(fakeRepo),
        deleteIngredient: DeleteIngredient(fakeRepo),
        markIngredientUsed: MarkIngredientUsed(fakeRepo),
        markIngredientDiscarded: MarkIngredientDiscarded(fakeRepo),
      );

      if (!sl.isRegistered<AppConfig>()) {
        sl.registerSingleton<AppConfig>(const AppConfig(
          geminiApiKey: 'test-key',
          geminiModel: 'gemini-1.5-flash',
        ));
      }
    });

    tearDown(() {
      inventoryCubit.close();
    });

    Widget buildSheetApp() {
      return BlocProvider<InventoryCubit>.value(
        value: inventoryCubit,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: ScanIngredientsSheet(),
          ),
        ),
      );
    }

    testWidgets('Renders ScanIngredientsSheet at 320dp width & 2.0 text scale without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(320, 750);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(buildSheetApp());
      await tester.pumpAndSettle();

      expect(find.text('Scan Ingredients'), findsOneWidget);
      expect(find.text('AI may be wrong, please check items before saving.'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Camera'), 100);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Gallery'), findsOneWidget);

      expect(tester.takeException(), isNull);
    });
  });
}
