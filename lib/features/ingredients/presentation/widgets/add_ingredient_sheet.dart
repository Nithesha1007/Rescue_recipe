import 'package:flutter/material.dart';
import '../../../../core/domain/ingredient_emoji.dart';
import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../voice/presentation/pages/voice_input_page.dart';
import '../../domain/entities/ingredient.dart';
import '../../domain/utils/ingredient_catalog.dart';

/// Full-height guided Add Ingredient bottom sheet with live preview, autocomplete,
/// category browse grid, quantity stepper with unit chips, expiry quick chips,
/// typical shelf life guidance (never auto-applied), and storage location tiles.
class AddIngredientSheet extends StatefulWidget {
  const AddIngredientSheet({
    super.key,
    required this.onAdd,
  });

  final Future<void> Function(Ingredient ingredient, bool addAnother) onAdd;

  static Future<void> show(
    BuildContext context, {
    required Future<void> Function(Ingredient ingredient, bool addAnother) onAdd,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddIngredientSheet(onAdd: onAdd),
    );
  }

  @override
  State<AddIngredientSheet> createState() => _AddIngredientSheetState();
}

class _AddIngredientSheetState extends State<AddIngredientSheet> {
  late final TextEditingController _nameController;
  IngredientCategory _selectedCategory = IngredientCategory.vegetables;

  double _quantity = 1.0;
  bool _hasQuantity = true;
  String _selectedUnit = 'pcs';
  DateTime? _selectedExpiryDate;
  StorageLocation _selectedStorage = StorageLocation.pantry;
  String? _didYouMeanSuggestion;
  List<String> _autocompleteSuggestions = const [];
  bool _isSaving = false;

  static const List<String> _unitChips = [
    'pcs', 'g', 'kg', 'ml', 'l', 'cup', 'tbsp', 'tsp', 'pack',
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _nameController.addListener(_onNameChanged);
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    final text = _nameController.text.trim();
    if (text.isNotEmpty) {
      final suggestion = IngredientCatalog.findDidYouMean(text);
      final defaultUnit = IngredientCatalog.getDefaultUnit(text);
      final matchedCategory = IngredientCatalog.getCategory(text);

      // Autocomplete from catalog
      final clean = text.toLowerCase();
      final matches = IngredientCatalog.getIngredientsForCategory(matchedCategory)
          .where((item) => item.toLowerCase().contains(clean) && item.toLowerCase() != clean)
          .take(4)
          .toList();

      setState(() {
        _didYouMeanSuggestion = suggestion;
        _selectedUnit = defaultUnit;
        _selectedCategory = matchedCategory;
        _autocompleteSuggestions = matches;
      });
    } else {
      setState(() {
        _didYouMeanSuggestion = null;
        _autocompleteSuggestions = const [];
      });
    }
  }

  void _selectIngredient(String canonicalName) {
    _nameController.text = canonicalName;
    _nameController.selection = TextSelection.fromPosition(
      TextPosition(offset: canonicalName.length),
    );
    setState(() {
      _selectedUnit = IngredientCatalog.getDefaultUnit(canonicalName);
      _selectedCategory = IngredientCatalog.getCategory(canonicalName);
      _didYouMeanSuggestion = null;
      _autocompleteSuggestions = const [];
    });
  }

  Future<void> _submit(bool addAnother) async {
    final rawName = _nameController.text.trim();
    if (rawName.isEmpty || _isSaving) return;

    setState(() => _isSaving = true);
    final canonicalName = IngredientVocabulary.resolve(rawName);

    final ingredient = Ingredient(
      id: 'ing_${DateTime.now().millisecondsSinceEpoch}',
      name: canonicalName,
      quantity: _hasQuantity ? _quantity : null,
      unit: _hasQuantity ? _selectedUnit : null,
      expiryDate: _selectedExpiryDate,
      addedAt: DateTime.now(),
      status: IngredientStatus.active,
      storage: _selectedStorage,
    );

    await widget.onAdd(ingredient, addAnother);

    if (mounted) {
      if (addAnother) {
        setState(() {
          _isSaving = false;
          _nameController.clear();
          _quantity = 1.0;
          _selectedExpiryDate = null;
          _didYouMeanSuggestion = null;
          _autocompleteSuggestions = const [];
        });
      } else {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final tokens = context.tokens;
    final currentName = _nameController.text.trim();
    final canonicalDisplay = currentName.isNotEmpty
        ? IngredientVocabulary.resolve(currentName)
        : 'Add Ingredient';
    final emoji = IngredientEmoji.get(currentName.isNotEmpty ? currentName : 'food');
    final shelfLifeDays = currentName.isNotEmpty
        ? IngredientCatalog.getTypicalShelfLifeDays(currentName)
        : null;

    final categoryItems = IngredientCatalog.getIngredientsForCategory(_selectedCategory);

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      maxChildSize: 0.96,
      minChildSize: 0.50,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Column(
            children: [
              // Sheet Handle
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),

              // Live Preview Card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.orange.withValues(alpha: 0.08),
                        theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: tokens.hairline),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: tokens.hairline),
                        ),
                        alignment: Alignment.center,
                        child: Text(emoji, style: AppTypography.largeEmoji),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentName.isNotEmpty
                                  ? (canonicalDisplay.isNotEmpty
                                      ? canonicalDisplay[0].toUpperCase() + canonicalDisplay.substring(1)
                                      : 'Add Ingredient')
                                  : 'Add Ingredient',
                              style: text.titleMedium?.copyWith(
                                fontFamily: AppTypography.headingFont,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_selectedCategory.emoji} ${_selectedCategory.displayName} • '
                              '${_hasQuantity ? '$_quantity $_selectedUnit' : 'As needed'} • '
                              '${_selectedStorage.displayName}',
                              style: text.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: AppSpacing.sm),

              // Scrollable Body
              Expanded(
                child: ListView(
                  key: const Key('add_ingredient_form_scroll'),
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
                  children: [
                    // Name Field with Search Icon, Clear button, and Mic button
                    TextField(
                      controller: _nameController,
                      style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        labelText: 'Ingredient name',
                        hintText: 'e.g. Tomatoes, Thakkali, Pyaaz, Milk',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (currentName.isNotEmpty)
                              IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 20),
                                onPressed: () => _nameController.clear(),
                                tooltip: 'Clear',
                              ),
                            IconButton(
                              icon: const Icon(Icons.mic_rounded, color: AppColors.orange, size: 22),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const VoiceInputPage()),
                                );
                              },
                              tooltip: 'Voice input',
                            ),
                          ],
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: BorderSide(color: tokens.hairline),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: BorderSide(color: tokens.hairline),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: const BorderSide(color: AppColors.orange, width: 1.5),
                        ),
                      ),
                    ),

                    // "Did you mean?" chip
                    if (_didYouMeanSuggestion != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ActionChip(
                          avatar: const Icon(Icons.auto_fix_high_rounded, size: 14, color: AppColors.orange),
                          label: Text('Did you mean $_didYouMeanSuggestion?'),
                          labelStyle: text.labelSmall?.copyWith(color: AppColors.orangeDark, fontWeight: FontWeight.bold),
                          backgroundColor: AppColors.orange.withValues(alpha: 0.1),
                          side: BorderSide(color: AppColors.orange.withValues(alpha: 0.3)),
                          onPressed: () => _selectIngredient(_didYouMeanSuggestion!),
                        ),
                      ),
                    ],

                    // Autocomplete Suggestions Chips
                    if (_autocompleteSuggestions.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _autocompleteSuggestions.map((match) {
                            return Padding(
                              padding: const EdgeInsets.only(right: AppSpacing.xs),
                              child: ActionChip(
                                avatar: Text(IngredientEmoji.get(match), style: AppTypography.cardMicro),
                                label: Text(match),
                                labelStyle: text.labelSmall,
                                backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                                side: BorderSide(color: tokens.hairline),
                                onPressed: () => _selectIngredient(match),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.lg),

                    // Category Browse Header & Emoji Badges
                    Text(
                      'Browse Categories',
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: IngredientCategory.values.map((cat) {
                          final isSel = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.sm),
                            child: InkWell(
                              onTap: () => setState(() => _selectedCategory = cat),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? AppColors.orange.withValues(alpha: 0.12)
                                      : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(AppRadius.md),
                                  border: Border.all(
                                    color: isSel ? AppColors.orange : tokens.hairline,
                                    width: isSel ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(cat.emoji, style: text.bodyMedium),
                                    const SizedBox(width: 6),
                                    Text(
                                      cat.displayName,
                                      style: text.labelSmall?.copyWith(
                                        color: isSel ? AppColors.orangeDark : theme.colorScheme.onSurface,
                                        fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.sm),

                    // Selected Category Items: 4-column emoji grid that WRAPS (no horizontal cut-off tiles)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final itemWidth = (constraints.maxWidth - (AppSpacing.xs * 3)) / 4;
                        return Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: categoryItems.map((item) {
                            final itemEmoji = IngredientEmoji.get(item);
                            final isSelected = currentName.toLowerCase() == item.toLowerCase();
                            return SizedBox(
                              width: itemWidth,
                              child: InkWell(
                                onTap: () => _selectIngredient(item),
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm, horizontal: 2),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.orange.withValues(alpha: 0.15)
                                        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                    border: Border.all(
                                      color: isSelected ? AppColors.orange : tokens.hairline,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(itemEmoji, style: AppTypography.artEmoji),
                                      const SizedBox(height: 2),
                                      Text(
                                        item,
                                        style: AppTypography.cardMicro,
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // Quantity Stepper and Unit Chips
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        Text('Quantity', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        Text('Specify quantity', style: text.labelSmall),
                        Switch(
                          value: _hasQuantity,
                          activeThumbColor: AppColors.orange,
                          onChanged: (val) => setState(() => _hasQuantity = val),
                        ),
                      ],
                    ),
                    if (_hasQuantity) ...[
                      Row(
                        children: [
                          IconButton.filledTonal(
                            icon: const Icon(Icons.remove_rounded),
                            onPressed: _quantity > 0.5 ? () => setState(() => _quantity -= 0.5) : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                            child: Text(
                              _quantity % 1 == 0 ? _quantity.toInt().toString() : _quantity.toStringAsFixed(1),
                              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Icons.add_rounded),
                            onPressed: () => setState(() => _quantity += 0.5),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: _unitChips.map((u) {
                          final isSel = _selectedUnit == u;
                          return ChoiceChip(
                            label: Text(u),
                            selected: isSel,
                            selectedColor: AppColors.orange,
                            side: BorderSide(color: isSel ? AppColors.orange : tokens.hairline),
                            labelStyle: TextStyle(
                              color: isSel ? AppColors.white : theme.colorScheme.onSurface,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                            ),
                            onSelected: (_) => setState(() => _selectedUnit = u),
                          );
                        }).toList(),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.lg),

                    // Expiry Date Selection
                    Text('Expiry Date', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.calendar_today_rounded, size: 14),
                          label: const Text('Today'),
                          side: BorderSide(color: tokens.hairline),
                          onPressed: () => setState(() => _selectedExpiryDate = DateTime.now()),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.calendar_today_rounded, size: 14),
                          label: const Text('Tomorrow'),
                          side: BorderSide(color: tokens.hairline),
                          onPressed: () => setState(() => _selectedExpiryDate = DateTime.now().add(const Duration(days: 1))),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.calendar_today_rounded, size: 14),
                          label: const Text('+3 days'),
                          side: BorderSide(color: tokens.hairline),
                          onPressed: () => setState(() => _selectedExpiryDate = DateTime.now().add(const Duration(days: 3))),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.calendar_today_rounded, size: 14),
                          label: const Text('+1 week'),
                          side: BorderSide(color: tokens.hairline),
                          onPressed: () => setState(() => _selectedExpiryDate = DateTime.now().add(const Duration(days: 7))),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.calendar_today_rounded, size: 14),
                          label: Text(_selectedExpiryDate != null
                              ? '${_selectedExpiryDate!.day}/${_selectedExpiryDate!.month}'
                              : 'Pick date'),
                          side: BorderSide(color: tokens.hairline),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedExpiryDate ?? DateTime.now(),
                              firstDate: DateTime.now().subtract(const Duration(days: 7)),
                              lastDate: DateTime.now().add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              setState(() => _selectedExpiryDate = picked);
                            }
                          },
                        ),
                        if (_selectedExpiryDate != null)
                          ActionChip(
                            label: const Text('Clear'),
                            side: BorderSide(color: tokens.hairline),
                            onPressed: () => setState(() => _selectedExpiryDate = null),
                          ),
                      ],
                    ),

                    // Shelf life advisory chip (tap required, never auto-applied)
                    if (shelfLifeDays != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ActionChip(
                          avatar: const Icon(Icons.lightbulb_outline_rounded, size: 14, color: AppColors.amber),
                          label: Text('Typical shelf life: about $shelfLifeDays days (approximate)'),
                          labelStyle: text.labelSmall,
                          side: BorderSide(color: tokens.hairline),
                          backgroundColor: AppColors.amber.withValues(alpha: 0.1),
                          onPressed: () {
                            setState(() {
                              _selectedExpiryDate = DateTime.now().add(Duration(days: shelfLifeDays));
                            });
                          },
                        ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.lg),

                    // Storage Location Selection (Matching Kitchen Storage Zone Tiles)
                    Text('Storage Location', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: StorageLocation.values.map((loc) {
                        final isSel = _selectedStorage == loc;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: InkWell(
                              onTap: () => setState(() => _selectedStorage = loc),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                decoration: BoxDecoration(
                                  color: isSel
                                      ? AppColors.orange.withValues(alpha: 0.12)
                                      : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(AppRadius.md),
                                  border: Border.all(
                                    color: isSel ? AppColors.orange : tokens.hairline,
                                    width: isSel ? 1.5 : 1,
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          loc.icon,
                                          size: 20,
                                          color: isSel ? AppColors.orange : theme.colorScheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          loc.displayName,
                                          style: text.labelSmall?.copyWith(
                                            color: isSel ? AppColors.orangeDark : theme.colorScheme.onSurface,
                                            fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),

              // Sticky Bottom Action Bar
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
                          label: 'Add another',
                          variant: AppButtonVariant.outlined,
                          onPressed: currentName.isNotEmpty && !_isSaving ? () => _submit(true) : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: AppButton(
                          label: 'Add and close',
                          variant: AppButtonVariant.filled,
                          onPressed: currentName.isNotEmpty && !_isSaving ? () => _submit(false) : null,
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
}
