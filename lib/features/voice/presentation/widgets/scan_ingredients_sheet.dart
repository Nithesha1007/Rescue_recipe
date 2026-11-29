import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../ingredients/domain/utils/ingredient_catalog.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../data/datasources/gemini_remote_datasource.dart';
import '../../domain/entities/extracted_ingredient.dart';
import '../widgets/extracted_ingredient_tile.dart';

class ScanIngredientsSheet extends StatefulWidget {
  const ScanIngredientsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const ScanIngredientsSheet(),
    );
  }

  @override
  State<ScanIngredientsSheet> createState() => _ScanIngredientsSheetState();
}

class _ScanIngredientsSheetState extends State<ScanIngredientsSheet> {
  final ImagePicker _picker = ImagePicker();
  bool _isAnalyzing = false;
  String? _errorMessage;
  XFile? _selectedImage;
  List<ExtractedIngredient> _extracted = [];

  bool get _hasKey {
    if (!sl.isRegistered<AppConfig>()) return false;
    return sl<AppConfig>().hasGeminiKey;
  }

  Future<void> _pickAndAnalyze(ImageSource source) async {
    setState(() {
      _errorMessage = null;
    });

    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );

      if (file == null) return;

      setState(() {
        _selectedImage = file;
        _isAnalyzing = true;
      });

      final bytes = await file.readAsBytes();
      final mimeType = file.mimeType ?? 'image/jpeg';

      if (!sl.isRegistered<GeminiRemoteDataSource>()) {
        throw Exception('AI remote data source is not registered.');
      }

      final ds = sl<GeminiRemoteDataSource>();
      final results = await ds.extractFromImage(
        imageBytes: bytes,
        mimeType: mimeType,
      );

      if (mounted) {
        setState(() {
          _isAnalyzing = false;
          _extracted = results;
          if (results.isEmpty) {
            _errorMessage = 'No ingredients identified in this photo. Try snapping clearer lighting or individual items.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
          final errStr = e.toString();
          if (errStr.contains('quota') || errStr.contains('429')) {
            _errorMessage = 'AI busy / rate limited. Please wait 15 seconds and try again.';
          } else if (errStr.contains('Socket') || errStr.contains('connection')) {
            _errorMessage = 'Unable to reach Gemini vision. Check internet connectivity.';
          } else {
            _errorMessage = 'Scanning failed: ${e.toString().replaceAll('Exception:', '').trim()}';
          }
        });
      }
    }
  }

  void _saveConfirmed() {
    final now = DateTime.now();
    for (final item in _extracted) {
      final canonical = IngredientVocabulary.resolve(item.name);
      final defaultShelf = IngredientCatalog.getShelfLifeDays(canonical) ?? 5;
      final defaultUnit = IngredientCatalog.getDefaultUnit(canonical);

      final ingredient = Ingredient(
        id: 'scan_${DateTime.now().microsecondsSinceEpoch}_$canonical',
        name: canonical,
        quantity: item.quantity ?? 1,
        unit: item.unit ?? defaultUnit,
        expiryDate: item.resolvedExpiry ?? now.add(Duration(days: defaultShelf)),
        addedAt: now,
      );
      context.read<InventoryCubit>().add(ingredient);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.photo_camera_rounded, color: AppColors.orange, size: 24),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'Scan Ingredients',
                          style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    if (!_hasKey) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.medium.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.medium.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.key_off_rounded, size: 36, color: AppColors.medium),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Scan needs internet and an AI key',
                              style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Visual ingredient recognition runs via Gemini Vision with --dart-define-from-file=env.json. You can still use Voice or manual entry.',
                              style: text.bodySmall?.copyWith(color: AppColors.inkSoft),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                    ],

                    if (_selectedImage != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: SizedBox(
                          height: 180,
                          width: double.infinity,
                          child: kIsWeb
                              ? Image.network(_selectedImage!.path, fit: BoxFit.cover)
                              : Image.file(File(_selectedImage!.path), fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    if (_isAnalyzing) ...[
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                          child: Column(
                            children: [
                              CircularProgressIndicator(color: AppColors.orange),
                              SizedBox(height: AppSpacing.md),
                              Text('Gemini Vision is analyzing ingredients in your photo...'),
                            ],
                          ),
                        ),
                      ),
                      const LoadingSkeletonList(count: 3),
                    ] else if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.critical.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.critical.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline_rounded, color: AppColors.critical),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: text.bodySmall?.copyWith(color: AppColors.critical),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    if (_extracted.isEmpty && !_isAnalyzing) ...[
                      Text(
                        'Take a photo of your countertop, pantry shelf, or receipt to automatically extract items and estimate shelf-life.',
                        style: text.bodyMedium?.copyWith(color: AppColors.inkSoft),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              icon: Icons.camera_alt_rounded,
                              label: 'Camera',
                              variant: AppButtonVariant.filled,
                              onPressed: () => _pickAndAnalyze(ImageSource.camera),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: AppButton(
                              icon: Icons.photo_library_rounded,
                              label: 'Gallery',
                              variant: AppButtonVariant.outlined,
                              onPressed: () => _pickAndAnalyze(ImageSource.gallery),
                            ),
                          ),
                        ],
                      ),
                    ],

                    if (_extracted.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Identified Items (${_extracted.length})',
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          TextButton.icon(
                            onPressed: () => _pickAndAnalyze(ImageSource.camera),
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Retake'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ...List.generate(_extracted.length, (index) {
                        final item = _extracted[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: ExtractedIngredientTile(
                            item: item,
                            onDelete: () {
                              setState(() {
                                _extracted.removeAt(index);
                              });
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: AppSpacing.lg),
                      AppButton(
                        icon: Icons.check_rounded,
                        label: 'Save ${_extracted.length} Items to Kitchen',
                        variant: AppButtonVariant.filled,
                        onPressed: _saveConfirmed,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
