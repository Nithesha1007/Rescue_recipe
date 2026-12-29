import 'package:flutter/material.dart';

import '../../../../core/domain/ingredient_vocabulary.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../voice/presentation/pages/voice_input_page.dart';
import '../../domain/entities/ingredient.dart';
import '../../domain/utils/ingredient_catalog.dart';
import 'ingredient_visual.dart';

/// Organised Add Ingredient bottom sheet:
/// - Compact header (selected image, name, close button)
/// - Sticky search bar + category chips
/// - 3-column ingredient grid (image + full name, no mid-word breaks)
/// - Grouped details panel (shown after selection): Quantity (stepper + unit
///   chips in one scroll row), Expiry (quick chips in one row + date picker),
///   Storage (Fridge / Freezer / Pantry segmented control)
/// - Sticky bottom buttons, enabled only after selection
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
    'pcs',
    'g',
    'kg',
    'ml',
    'l',
    'cup',
    'tbsp',
    'tsp',
    'pack',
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

      final clean = text.toLowerCase();
      final matches = IngredientCatalog.getIngredientsForCategory(matchedCategory)
          .where((item) =>
              item.toLowerCase().contains(clean) && item.toLowerCase() != clean)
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

  String _titleCase(String s) {
    final trimmed = s.trim();
    if (trimmed.isEmpty) return trimmed;
    return trimmed
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final tokens = context.tokens;

    final currentName = _nameController.text.trim();
    final hasSelection = currentName.isNotEmpty;
    final canonicalDisplay = hasSelection
        ? _titleCase(IngredientVocabulary.resolve(currentName))
        : 'Add Ingredient';
    final shelfLifeDays = hasSelection
        ? IngredientCatalog.getTypicalShelfLifeDays(currentName)
        : null;
    final categoryItems =
        IngredientCatalog.getIngredientsForCategory(_selectedCategory);

    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      maxChildSize: 0.96,
      minChildSize: 0.50,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
          ),
          child: Column(
            children: [
              // Drag handle
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),

              // 1. Compact Header: selected ingredient image, name, close button
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    if (hasSelection)
                      IngredientVisual(
                        name: currentName,
                        size: 36,
                      )
                    else
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.orange.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: const Icon(
                          Icons.add_shopping_cart_rounded,
                          size: 20,
                          color: AppColors.orangeDark,
                        ),
                      ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        canonicalDisplay,
                        style: text.titleLarge?.copyWith(
                          fontFamily: AppTypography.headingFont,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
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

              // 2. Sticky Search Bar + Category Chips
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _nameController,
                      style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        isDense: true,
                        labelText: 'Ingredient name',
                        hintText: 'e.g. Tomatoes, Thakkali, Pyaaz, Milk',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasSelection)
                              IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 20),
                                onPressed: () => _nameController.clear(),
                                tooltip: 'Clear',
                              ),
                            IconButton(
                              icon: const Icon(
                                Icons.mic_rounded,
                                color: AppColors.orange,
                                size: 22,
                              ),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const VoiceInputPage(),
                                  ),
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
                          borderSide:
                              const BorderSide(color: AppColors.orange, width: 1.5),
                        ),
                      ),
                    ),
                    if (_didYouMeanSuggestion != null) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ActionChip(
                          avatar: const Icon(
                            Icons.auto_fix_high_rounded,
                            size: 14,
                            color: AppColors.orange,
                          ),
                          label: Text('Did you mean $_didYouMeanSuggestion?'),
                          labelStyle: text.labelSmall?.copyWith(
                            color: AppColors.orangeDark,
                            fontWeight: FontWeight.bold,
                          ),
                          backgroundColor: AppColors.orange.withValues(alpha: 0.1),
                          side: BorderSide(
                            color: AppColors.orange.withValues(alpha: 0.3),
                          ),
                          onPressed: () =>
                              _selectIngredient(_didYouMeanSuggestion!),
                        ),
                      ),
                    ],
                    if (_autocompleteSuggestions.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _autocompleteSuggestions.map((match) {
                            return Padding(
                              padding: const EdgeInsets.only(right: AppSpacing.xs),
                              child: ActionChip(
                                avatar: IngredientVisual(name: match, size: 18),
                                label: Text(_titleCase(match)),
                                labelStyle: text.labelSmall,
                                backgroundColor: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.5),
                                side: BorderSide(color: tokens.hairline),
                                onPressed: () => _selectIngredient(match),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: IngredientCategory.values.map((cat) {
                          final isSel = _selectedCategory == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.sm),
                            child: ChoiceChip(
                              avatar: cat == IngredientCategory.spicesStaples
                                  ? Icon(
                                      Icons.spa_rounded,
                                      size: 16,
                                      color: isSel
                                          ? AppColors.orangeDark
                                          : scheme.onSurfaceVariant,
                                    )
                                  : Text(
                                      cat.emoji,
                                      style: text.bodyMedium,
                                    ),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(cat.displayName, maxLines: 1),
                              ),
                              selected: isSel,
                              showCheckmark: false,
                              selectedColor:
                                  AppColors.orange.withValues(alpha: 0.14),
                              side: BorderSide(
                                color: isSel ? AppColors.orange : tokens.hairline,
                              ),
                              labelStyle: text.labelSmall?.copyWith(
                                color: isSel
                                    ? AppColors.orangeDark
                                    : scheme.onSurface,
                                fontWeight:
                                    isSel ? FontWeight.w700 : FontWeight.w500,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedCategory = cat),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: tokens.hairline),

              // 3. Scrollable 3-column Grid + Grouped Details Panel
              Expanded(
                child: ListView(
                  key: const Key('add_ingredient_form_scroll'),
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  children: [
                    // 4-column Grid: big art filling tile + Title Case name below, no inner background
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: EdgeInsets.zero,
                      itemCount: categoryItems.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        mainAxisSpacing: AppSpacing.sm,
                        crossAxisSpacing: AppSpacing.xs,
                        childAspectRatio: 0.78,
                      ),
                      itemBuilder: (context, index) {
                        final item = categoryItems[index];
                        final isSelected =
                            currentName.toLowerCase() == item.toLowerCase();
                        final label = _titleCase(item);
                        final hasSpace = label.contains(' ');

                        return InkWell(
                          onTap: () => _selectIngredient(item),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.orange.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              border: isSelected
                                  ? Border.all(
                                      color: AppColors.orange,
                                      width: 1.5,
                                    )
                                  : null,
                            ),
                            child: Stack(
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Center(
                                        child: IngredientVisual(
                                          name: item,
                                          size: 54,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    LayoutBuilder(
                                      builder: (context, constraints) {
                                        final style = text.labelSmall?.copyWith(
                                          color: isSelected
                                              ? AppColors.orangeDark
                                              : scheme.onSurface,
                                          fontWeight: isSelected
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          height: 1.15,
                                        );
                                        if (!hasSpace) {
                                          return FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              label,
                                              maxLines: 1,
                                              softWrap: false,
                                              textAlign: TextAlign.center,
                                              style: style,
                                            ),
                                          );
                                        }
                                        return SizedBox(
                                          width: constraints.maxWidth,
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                maxWidth: constraints.maxWidth,
                                              ),
                                              child: Text(
                                                label,
                                                maxLines: 2,
                                                softWrap: true,
                                                textAlign: TextAlign.center,
                                                style: style,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                                if (isSelected)
                                  const Positioned(
                                    top: 0,
                                    right: 0,
                                    child: Icon(
                                      Icons.check_circle_rounded,
                                      size: 16,
                                      color: AppColors.orange,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    // 4. Details Panel (shown after selection)
                    if (hasSelection) ...[
                      const SizedBox(height: AppSpacing.lg),

                      // Quantity Section: stepper + unit chips in ONE scroll row
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Quantity',
                                    style: text.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text('Specify', style: text.labelSmall),
                                const SizedBox(width: AppSpacing.xs),
                                Switch(
                                  value: _hasQuantity,
                                  onChanged: (val) =>
                                      setState(() => _hasQuantity = val),
                                ),
                              ],
                            ),
                            if (_hasQuantity) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  IconButton.filledTonal(
                                    icon: const Icon(Icons.remove_rounded),
                                    constraints: const BoxConstraints.tightFor(
                                      width: 36,
                                      height: 36,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed: _quantity > 0.5
                                        ? () =>
                                            setState(() => _quantity -= 0.5)
                                        : null,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                    ),
                                    child: Text(
                                      _quantity % 1 == 0
                                          ? _quantity.toInt().toString()
                                          : _quantity.toStringAsFixed(1),
                                      style: text.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  IconButton.filledTonal(
                                    icon: const Icon(Icons.add_rounded),
                                    constraints: const BoxConstraints.tightFor(
                                      width: 36,
                                      height: 36,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed: () =>
                                        setState(() => _quantity += 0.5),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        children: _unitChips.map((u) {
                                          final isSel = _selectedUnit == u;
                                          return Padding(
                                            padding: const EdgeInsets.only(
                                              right: AppSpacing.xs,
                                            ),
                                            child: ChoiceChip(
                                              label: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(u, maxLines: 1),
                                              ),
                                              selected: isSel,
                                              selectedColor: AppColors.orange,
                                              side: BorderSide(
                                                color: isSel
                                                    ? AppColors.orange
                                                    : tokens.hairline,
                                              ),
                                              labelStyle: TextStyle(
                                                color: isSel
                                                    ? AppColors.white
                                                    : scheme.onSurface,
                                                fontWeight: isSel
                                                    ? FontWeight.bold
                                                    : FontWeight.normal,
                                              ),
                                              onSelected: (_) => setState(
                                                () => _selectedUnit = u,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Expiry Section: quick chips in ONE row + date picker
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Expiry Date',
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  _expiryChip(
                                    label: 'Today',
                                    onTap: () => setState(
                                      () => _selectedExpiryDate = DateTime.now(),
                                    ),
                                  ),
                                  _expiryChip(
                                    label: 'Tomorrow',
                                    onTap: () => setState(
                                      () => _selectedExpiryDate =
                                          DateTime.now().add(const Duration(days: 1)),
                                    ),
                                  ),
                                  _expiryChip(
                                    label: '+3 days',
                                    onTap: () => setState(
                                      () => _selectedExpiryDate =
                                          DateTime.now().add(const Duration(days: 3)),
                                    ),
                                  ),
                                  _expiryChip(
                                    label: '+1 week',
                                    onTap: () => setState(
                                      () => _selectedExpiryDate =
                                          DateTime.now().add(const Duration(days: 7)),
                                    ),
                                  ),
                                  _expiryChip(
                                    icon: Icons.calendar_today_rounded,
                                    label: _selectedExpiryDate != null
                                        ? '${_selectedExpiryDate!.day}/${_selectedExpiryDate!.month}'
                                        : 'Pick date',
                                    onTap: () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate:
                                            _selectedExpiryDate ?? DateTime.now(),
                                        firstDate: DateTime.now()
                                            .subtract(const Duration(days: 7)),
                                        lastDate: DateTime.now()
                                            .add(const Duration(days: 365)),
                                      );
                                      if (picked != null) {
                                        setState(
                                          () => _selectedExpiryDate = picked,
                                        );
                                      }
                                    },
                                  ),
                                  if (_selectedExpiryDate != null)
                                    _expiryChip(
                                      label: 'Clear',
                                      onTap: () => setState(
                                        () => _selectedExpiryDate = null,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (shelfLifeDays != null) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: ActionChip(
                                  avatar: const Icon(
                                    Icons.lightbulb_outline_rounded,
                                    size: 14,
                                    color: AppColors.amber,
                                  ),
                                  label: Text(
                                    'Typical shelf life: about $shelfLifeDays days (approximate)',
                                  ),
                                  labelStyle: text.labelSmall,
                                  side: BorderSide(color: tokens.hairline),
                                  backgroundColor:
                                      AppColors.amber.withValues(alpha: 0.1),
                                  onPressed: () {
                                    setState(() {
                                      _selectedExpiryDate = DateTime.now()
                                          .add(Duration(days: shelfLifeDays));
                                    });
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Storage Section: Fridge / Freezer / Pantry segmented control
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Storage Location',
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerHighest
                                    .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(AppRadius.md),
                                border: Border.all(color: tokens.hairline),
                              ),
                              child: Row(
                                children: StorageLocation.values.map((loc) {
                                  final isSel = _selectedStorage == loc;
                                  return Expanded(
                                    child: InkWell(
                                      onTap: () =>
                                          setState(() => _selectedStorage = loc),
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.sm),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: AppSpacing.sm,
                                          horizontal: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSel
                                              ? AppColors.orange
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.sm,
                                          ),
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                loc.icon,
                                                size: 16,
                                                color: isSel
                                                    ? AppColors.white
                                                    : scheme.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                loc.displayName,
                                                maxLines: 1,
                                                style: text.labelSmall?.copyWith(
                                                  color: isSel
                                                      ? AppColors.white
                                                      : scheme.onSurface,
                                                  fontWeight: isSel
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),

              // 5. Sticky Bottom Action Bar (enabled only after selection)
              Container(
                padding: const EdgeInsets.all(AppSpacing.lg),
                decoration: BoxDecoration(
                  color: scheme.surface,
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
                          onPressed: hasSelection && !_isSaving
                              ? () => _submit(true)
                              : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: AppButton(
                          label: 'Add and close',
                          variant: AppButtonVariant.filled,
                          onPressed: hasSelection && !_isSaving
                              ? () => _submit(false)
                              : null,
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

  Widget _expiryChip({
    required String label,
    required VoidCallback onTap,
    IconData icon = Icons.calendar_today_rounded,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: ActionChip(
        avatar: Icon(icon, size: 14),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1),
        ),
        side: BorderSide(color: context.tokens.hairline),
        onPressed: onTap,
      ),
    );
  }
}
