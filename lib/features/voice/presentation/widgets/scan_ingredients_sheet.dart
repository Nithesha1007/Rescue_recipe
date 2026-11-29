import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../ingredients/domain/utils/ingredient_catalog.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../data/datasources/gemini_remote_datasource.dart';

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

class _EditableScannedItem {
  _EditableScannedItem({
    required this.id,
    required String name,
    required this.quantity,
    required this.unit,
    required this.expiryDate,
    required this.categoryGroup,
    required this.confidence,
  }) : controller = TextEditingController(text: name);

  final String id;
  final TextEditingController controller;
  double? quantity;
  String unit;
  DateTime? expiryDate;
  String categoryGroup;
  final double confidence;

  String get name => controller.text.trim();
  String get displayName =>
      name.isNotEmpty ? name[0].toUpperCase() + name.substring(1) : '';

  void dispose() {
    controller.dispose();
  }
}

class _ScanIngredientsSheetState extends State<ScanIngredientsSheet> {
  final ImagePicker _picker = ImagePicker();
  bool _isAnalyzing = false;
  String? _errorMessage;
  XFile? _selectedImage;
  final List<_EditableScannedItem> _items = [];

  static const List<String> _categoryOrder = [
    'Vegetables',
    'Fruits',
    'Meat and Fish',
    'Dairy',
    'Grains',
    'Other',
  ];

  static const Map<String, String> _categoryEmoji = {
    'Vegetables': '🥦',
    'Fruits': '🍎',
    'Meat and Fish': '🍗',
    'Dairy': '🥛',
    'Grains': '🌾',
    'Other': '🧂',
  };

  bool get _hasKey {
    if (!sl.isRegistered<AppConfig>()) return false;
    return sl<AppConfig>().hasGeminiKey;
  }

  String get _activeModel {
    if (!sl.isRegistered<AppConfig>()) return 'gemini-1.5-flash';
    return sl<AppConfig>().geminiModel;
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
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

      await _runVisionAnalysis(file);
    } catch (e) {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
          _errorMessage = _diagnoseError(e);
        });
      }
    }
  }

  Future<void> _runVisionAnalysis(XFile file) async {
    if (!_hasKey) {
      setState(() {
        _isAnalyzing = false;
        _errorMessage =
            'Gemini API key is missing. Add GEMINI_API_KEY to env.json with --dart-define-from-file.';
      });
      return;
    }

    try {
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
        final now = DateTime.now();
        for (final item in _items) {
          item.dispose();
        }
        _items.clear();

        for (final extracted in results) {
          final canonical = IngredientVocabulary.resolve(extracted.name);
          final defaultShelf =
              IngredientCatalog.getShelfLifeDays(canonical) ?? 5;
          final defaultUnit = IngredientCatalog.getDefaultUnit(canonical);

          _items.add(
            _EditableScannedItem(
              id: 'scan_${DateTime.now().microsecondsSinceEpoch}_$canonical',
              name: canonical,
              quantity: extracted.quantity ?? 1.0,
              unit: extracted.unit?.isNotEmpty == true
                  ? extracted.unit!
                  : defaultUnit,
              expiryDate: extracted.resolvedExpiry ??
                  now.add(Duration(days: defaultShelf)),
              categoryGroup: extracted.categoryGroup,
              confidence: extracted.confidence,
            ),
          );
        }

        setState(() {
          _isAnalyzing = false;
          if (_items.isEmpty) {
            _errorMessage =
                'No ingredients could be identified in this photo. Try snapping with clearer lighting or closer framing.';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
          _errorMessage = _diagnoseError(e);
        });
      }
    }
  }

  String _diagnoseError(Object error) {
    final errStr = error.toString().toLowerCase();
    if (errStr.contains('no key') || errStr.contains('missing')) {
      return 'Gemini API key is missing. Run with --dart-define-from-file=env.json.';
    }
    if (errStr.contains('socket') ||
        errStr.contains('network') ||
        errStr.contains('connection')) {
      return 'No internet connection. Please check your network and tap Retry.';
    }
    if (errStr.contains('429') || errStr.contains('quota') || errStr.contains('rate limit')) {
      return 'AI rate limit reached (429). Please wait a moment and tap Retry.';
    }
    if (errStr.contains('timeout') || errStr.contains('timed out')) {
      return 'Vision request timed out. Please check your connection and tap Retry.';
    }
    if (errStr.contains('401') || errStr.contains('403') || errStr.contains('unauthorized')) {
      return 'Gemini API key unauthorized (401/403). Check key validity in env.json.';
    }
    return 'Scanning failed: ${error.toString().replaceAll('Exception:', '').trim()}';
  }

  void _saveConfirmed() {
    final now = DateTime.now();
    int savedCount = 0;

    for (final item in _items) {
      final name = item.name.isEmpty ? 'Ingredient' : item.name;
      final canonical = IngredientVocabulary.resolve(name);
      final defaultShelf = IngredientCatalog.getShelfLifeDays(canonical) ?? 5;

      final ingredient = Ingredient(
        id: 'scan_${DateTime.now().microsecondsSinceEpoch}_$canonical',
        name: canonical,
        quantity: item.quantity ?? 1.0,
        unit: item.unit.isNotEmpty ? item.unit : 'pcs',
        expiryDate: item.expiryDate ?? now.add(Duration(days: defaultShelf)),
        addedAt: now,
        storage: StorageLocation.fridge,
      );
      context.read<InventoryCubit>().add(ingredient);
      savedCount++;
    }

    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Saved $savedCount scanned ingredient${savedCount == 1 ? "" : "s"} to Kitchen!'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final tokens = context.tokens;

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.50,
      maxChildSize: 0.98,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Column(
            children: [
              // Sheet handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),

              // Header bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.xs),
                child: Row(
                  children: [
                    const Icon(Icons.photo_camera_rounded, color: AppColors.orange, size: 24),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Scan Ingredients',
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Model: $_activeModel',
                            style: AppTypography.cardMicro.copyWith(color: AppColors.inkSoft),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Scrollable body
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    // Disclaimer chip
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.medium.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.medium.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline_rounded, color: AppColors.medium, size: 18),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'AI may be wrong, please check items before saving.',
                              style: text.bodySmall?.copyWith(
                                color: AppColors.medium,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Photo preview with shimmer/overlay when analyzing
                    if (_selectedImage != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: SizedBox(
                              height: 160,
                              width: double.infinity,
                              child: kIsWeb
                                  ? Image.network(_selectedImage!.path, fit: BoxFit.cover)
                                  : Image.file(File(_selectedImage!.path), fit: BoxFit.cover),
                            ),
                          ),
                          if (_isAnalyzing)
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.black45,
                                  borderRadius: BorderRadius.circular(AppRadius.md),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        color: AppColors.white,
                                        strokeWidth: 3,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      'Looking at your photo...',
                                      style: text.titleSmall?.copyWith(
                                        color: AppColors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Loading skeleton while analyzing
                    if (_isAnalyzing) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                        child: LoadingSkeletonList(count: 3),
                      ),
                    ] else if (_errorMessage != null) ...[
                      // Error display with friendly message and Retry button
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.critical.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.critical.withValues(alpha: 0.3)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.error_outline_rounded, color: AppColors.critical),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Text(
                                    'Scan Diagnosis',
                                    style: text.titleSmall?.copyWith(
                                      color: AppColors.critical,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _errorMessage!,
                              style: text.bodySmall?.copyWith(color: AppColors.critical),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                if (_selectedImage != null)
                                  FilledButton.tonal(
                                    onPressed: () => _runVisionAnalysis(_selectedImage!),
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                      minimumSize: Size.zero,
                                    ),
                                    child: const Text('Retry'),
                                  ),
                                const SizedBox(width: AppSpacing.sm),
                                OutlinedButton(
                                  onPressed: () => _pickAndAnalyze(ImageSource.camera),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    minimumSize: Size.zero,
                                  ),
                                  child: const Text('New Photo'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    // Initial state when no photo has been selected
                    if (_items.isEmpty && !_isAnalyzing && _errorMessage == null) ...[
                      Text(
                        'Snap a photo of your groceries, fridge shelves, or countertop to automatically detect items and estimate shelf-life.',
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
                      const SizedBox(height: AppSpacing.xl),
                    ],

                    // Grouped results by category
                    if (_items.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Identified Items (${_items.length})',
                            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          TextButton.icon(
                            onPressed: () => _pickAndAnalyze(ImageSource.camera),
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Retake'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      for (final category in _categoryOrder)
                        if (_items.any((i) => i.categoryGroup == category))
                          _buildCategoryGroupSection(context, category),
                    ],
                  ],
                ),
              ),

              // Sticky Bottom Action Bar
              if (_items.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(top: BorderSide(color: tokens.hairline)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Scan another',
                            variant: AppButtonVariant.outlined,
                            onPressed: () => _pickAndAnalyze(ImageSource.camera),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: AppButton(
                            label: 'Confirm and save',
                            variant: AppButtonVariant.filled,
                            onPressed: _items.isNotEmpty ? _saveConfirmed : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCategoryGroupSection(BuildContext context, String category) {
    final text = Theme.of(context).textTheme;
    final emoji = _categoryEmoji[category] ?? '🍽️';
    final groupItems = _items.where((i) => i.categoryGroup == category).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: text.titleMedium),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '$category (${groupItems.length})',
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final item in groupItems)
            _buildScannedItemCard(context, item),
        ],
      ),
    );
  }

  Widget _buildScannedItemCard(
    BuildContext context,
    _EditableScannedItem item,
  ) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final tokens = context.tokens;
    final itemEmoji = IngredientEmoji.forIngredient(item.name);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isToday =
        item.expiryDate != null && DateUtils.isSameDay(item.expiryDate, today);
    final isTomorrow = item.expiryDate != null &&
        DateUtils.isSameDay(item.expiryDate, today.add(const Duration(days: 1)));
    final is3Days = item.expiryDate != null &&
        DateUtils.isSameDay(item.expiryDate, today.add(const Duration(days: 3)));
    final is1Week = item.expiryDate != null &&
        DateUtils.isSameDay(item.expiryDate, today.add(const Duration(days: 7)));
    final isNoDate = item.expiryDate == null;

    const units = ['pcs', 'g', 'kg', 'ml', 'l', 'cup', 'tbsp', 'pack'];

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: tokens.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row: Emoji + Editable Name + Delete
          Row(
            children: [
              Text(itemEmoji, style: AppTypography.largeEmoji),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TextField(
                  controller: item.controller,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'Item name',
                    contentPadding: EdgeInsets.zero,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.critical),
                tooltip: 'Remove item',
                onPressed: () {
                  setState(() {
                    item.dispose();
                    _items.remove(item);
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

          // Quantity Stepper
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              Text('Quantity:', style: text.bodySmall?.copyWith(color: AppColors.inkSoft)),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: (item.quantity ?? 1) > 0.5
                        ? () {
                            setState(() {
                              final curr = item.quantity ?? 1.0;
                              item.quantity = curr > 1 ? curr - 1 : 0.5;
                            });
                          }
                        : null,
                  ),
                  Text(
                    '${item.quantity == null ? "1" : item.quantity! % 1 == 0 ? item.quantity!.toInt().toString() : item.quantity!.toStringAsFixed(1)} ${item.unit}',
                    style: text.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () {
                      setState(() {
                        item.quantity = (item.quantity ?? 0.0) + 1.0;
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),

          // Unit Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: units.map((u) {
                final isSel = item.unit.toLowerCase() == u.toLowerCase();
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(u, style: AppTypography.chipLabel),
                    selected: isSel,
                    onSelected: (_) => setState(() => item.unit = u),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),

          // Expiry Quick Chips
          Text('Expiry estimate:', style: text.bodySmall?.copyWith(color: AppColors.inkSoft)),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  label: const Text('Today', style: AppTypography.chipLabel),
                  backgroundColor: isToday ? AppColors.critical.withValues(alpha: 0.15) : null,
                  onPressed: () => setState(() => item.expiryDate = today),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('Tomorrow', style: AppTypography.chipLabel),
                  backgroundColor: isTomorrow ? AppColors.high.withValues(alpha: 0.15) : null,
                  onPressed: () => setState(() => item.expiryDate = today.add(const Duration(days: 1))),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('+3 days', style: AppTypography.chipLabel),
                  backgroundColor: is3Days ? AppColors.medium.withValues(alpha: 0.15) : null,
                  onPressed: () => setState(() => item.expiryDate = today.add(const Duration(days: 3))),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('+1 week', style: AppTypography.chipLabel),
                  backgroundColor: is1Week ? AppColors.low.withValues(alpha: 0.15) : null,
                  onPressed: () => setState(() => item.expiryDate = today.add(const Duration(days: 7))),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  label: const Text('No date', style: AppTypography.chipLabel),
                  backgroundColor: isNoDate ? AppColors.unknown.withValues(alpha: 0.15) : null,
                  onPressed: () => setState(() => item.expiryDate = null),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
