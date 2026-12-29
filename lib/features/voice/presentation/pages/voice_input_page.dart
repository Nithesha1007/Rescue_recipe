import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_state.dart';
import '../../../../core/widgets/expiry_disclaimer.dart';
import '../../../../core/widgets/loading_skeleton.dart';
import '../../../../core/widgets/responsive_builder.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/staggered_entry.dart';
import '../../../../core/widgets/voice_orb.dart';
import '../../../ingredients/domain/entities/ingredient.dart';
import '../../../ingredients/presentation/cubit/inventory_cubit.dart';
import '../../../ingredients/presentation/cubit/inventory_state.dart';
import '../../../ingredients/presentation/widgets/ingredient_form_sheet.dart';
import '../../../ingredients/presentation/widgets/ingredient_visual.dart';
import '../../../recipes/data/datasources/offline_recipe_source.dart';
import '../../../recipes/domain/entities/diet_tag.dart';
import '../../../recipes/domain/entities/ranked_recipe.dart';
import '../../../recipes/domain/utils/rescue_first_ranker.dart';
import '../../../recipes/presentation/pages/recipe_detail_page.dart';
import '../../../settings/domain/entities/cuisine_tag.dart';
import '../../../settings/domain/entities/user_preferences.dart';
import '../../../settings/presentation/cubit/settings_cubit.dart';
import '../../domain/entities/extracted_ingredient.dart';
import '../bloc/voice_input_bloc.dart';
import '../bloc/voice_input_event.dart';
import '../bloc/voice_input_state.dart';
import '../widgets/extracted_ingredient_tile.dart';

class VoiceInputPage extends StatefulWidget {
  const VoiceInputPage({super.key});

  @override
  State<VoiceInputPage> createState() => _VoiceInputPageState();
}

class _VoiceInputPageState extends State<VoiceInputPage> {
  late final TextEditingController _transcriptController;
  late final TextEditingController _correctionController;
  String _currentLocale = 'en_IN';
  bool _isConfirming = false;

  Widget _buildLanguageChipRow(BuildContext context) {
    VoiceInputLanguage voiceLang = VoiceInputLanguage.english;
    try {
      final prefs = context.watch<SettingsCubit>().state.preferences;
      voiceLang = prefs.voiceInputLanguage;
      if (voiceLang == VoiceInputLanguage.auto) {
        voiceLang = prefs.appLanguage.defaultVoiceLanguage;
      }
    } catch (_) {}

    final bloc = context.watch<VoiceInputBloc>();
    final showFallbackChip = bloc.fallbackToLiveNotice;
    final unsupportedNotice = bloc.unsupportedLocaleNotice;

    const availableOptions = [
      (VoiceInputLanguage.english, 'English', 'en_IN'),
      (VoiceInputLanguage.tamil, 'Tamil', 'ta_IN'),
      (VoiceInputLanguage.hindi, 'Hindi', 'hi_IN'),
    ];

    return Column(
      children: [
        if (showFallbackChip)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.amber.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info_outline_rounded, size: 14, color: AppColors.amber),
                const SizedBox(width: 4),
                Text(
                  'Using on-device voice',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.amber,
                      ),
                ),
              ],
            ),
          ),
        if (unsupportedNotice != null)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: AppColors.amber.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.warning_amber_rounded, size: 14, color: AppColors.amber),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    unsupportedNotice,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.amber,
                        ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(50, 24),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => openAppSettings(),
                  child: Text(
                    'Settings',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.orange,
                          decoration: TextDecoration.underline,
                        ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: context.tokens.hairline),
          ),
          child: Row(
            children: availableOptions.map((opt) {
              final isSelected = voiceLang == opt.$1;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  onTap: () {
                    context.read<SettingsCubit>().updateVoiceInputLanguage(opt.$1);
                    setState(() => _currentLocale = opt.$3);
                    bloc.add(StartListening(
                      localeId: opt.$3,
                      isAutoMode: false,
                    ));
                  },
                  child: AnimatedContainer(
                    duration: AppDurations.fast,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                      horizontal: 6,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.orange : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          opt.$2,
                          maxLines: 1,
                          style: AppTypography.chipLabel.copyWith(
                            color: isSelected
                                ? AppColors.white
                                : Theme.of(context).colorScheme.onSurface,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    final currentState = context.read<VoiceInputBloc>().state;
    final initialText =
        currentState is VoiceInputEditing ? currentState.transcript : '';
    _transcriptController = TextEditingController(text: initialText);
    _correctionController = TextEditingController();
  }

  @override
  void dispose() {
    _transcriptController.dispose();
    _correctionController.dispose();
    super.dispose();
  }

  Future<void> _onEditItem(int index, ExtractedIngredient item) async {
    final ingredient = Ingredient(
      id: index.toString(),
      name: item.name,
      quantity: item.quantity,
      unit: item.unit,
      expiryDate: item.resolvedExpiry,
      addedAt: DateTime.now(),
    );

    final updated = await IngredientFormSheet.show(context, initial: ingredient);
    if (updated != null && mounted) {
      context.read<VoiceInputBloc>().add(EditExtractedItem(
            index: index,
            updatedItem: ExtractedIngredient(
              name: updated.name,
              quantity: updated.quantity,
              unit: updated.unit,
              expiryPhrase: item.expiryPhrase,
              resolvedExpiry: updated.expiryDate,
              expiryUnderstood: true,
            ),
          ));
    }
  }

  /// Evaluates top instant recipe matches in Dart using currently confirmed items
  List<RankedRecipe> _getInstantRecipes(List<ExtractedIngredient> items) {
    if (items.isEmpty) return const [];

    final inventoryState = context.read<InventoryCubit>().state;
    final List<Ingredient> activeInventory = inventoryState is InventoryLoaded
        ? inventoryState.items
        : const [];

    // Map extracted items into transient inventory objects
    final transientItems = items.map((e) {
      return Ingredient(
        id: 'transient_${e.name}',
        name: e.name,
        quantity: e.quantity,
        unit: e.unit,
        expiryDate: e.resolvedExpiry ?? DateTime.now().add(const Duration(days: 3)),
        addedAt: DateTime.now(),
      );
    }).toList();

    // Combined inventory pool
    final combinedInventory = [...activeInventory, ...transientItems];

    DietTag diet = DietTag.vegan;
    CuisineTag cuisine = CuisineTag.any;
    try {
      final prefs = context.read<SettingsCubit>().state.preferences;
      diet = prefs.diet;
      cuisine = prefs.cuisine;
    } catch (_) {}

    final ranked = RescueFirstRanker.rank(
      recipes: OfflineRecipeSource.recipes,
      inventory: combinedInventory,
      dietPreference: diet,
      cuisinePreference: cuisine,
    );

    return ranked.take(3).toList();
  }

  Widget _buildInstantRecipeStrip(
      BuildContext context, List<ExtractedIngredient> items) {
    final instantRecipes = _getInstantRecipes(items);
    if (instantRecipes.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            const Icon(
              Icons.outdoor_grill_rounded,
              size: AppSizes.iconSm,
              color: AppColors.orange,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'You can cook now with these items',
                style: context.text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: context.colors.onSurface,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 105,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: instantRecipes.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final ranked = instantRecipes[index];
              final recipe = ranked.recipe;
              return InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RecipeDetailPage(rankedRecipe: ranked),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Container(
                  width: 200,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: context.colors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(
                      color: AppColors.orange.withValues(alpha: 0.3),
                      width: 0.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        recipe.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule,
                              size: 12, color: context.colors.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Text(
                            '${recipe.minutes}m',
                            style: context.text.labelSmall?.copyWith(
                              color: context.colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.lime.withValues(alpha: 0.2),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                ranked.missingIngredients.isEmpty
                                    ? 'Ready to cook'
                                    : 'Missing ${ranked.missingIngredients.length}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelSmall?.copyWith(
                                  color: AppColors.forest,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<VoiceInputBloc, VoiceInputState>(
      listener: (context, state) {
        if (state is VoiceInputSaved) {
          context.read<InventoryCubit>().loadIngredients();
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                    'Added ${state.count} ${state.count == 1 ? "ingredient" : "ingredients"} to My Kitchen!'),
              ),
            );
          Navigator.of(context).pop();
        } else if (state is VoiceInputEditing) {
          if (_transcriptController.text != state.transcript) {
            _transcriptController.value = TextEditingValue(
              text: state.transcript,
              selection: TextSelection.collapsed(offset: state.transcript.length),
            );
          }
        }
      },
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Voice Rescue'),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () {
                context.read<VoiceInputBloc>().add(const CancelVoiceInput());
                Navigator.of(context).pop();
              },
            ),
          ),
          body: SafeArea(
            child: ContentContainer(
              vertical: AppSpacing.md,
              child: _buildBody(context, state),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, VoiceInputState state) {
    if (state is VoiceInputRequestingPermission) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state is VoiceInputPermissionDenied) {
      return _buildPermissionDeniedView(context, state.isPermanent);
    }

    if (state is VoiceInputExtracting || state is VoiceInputSaving) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const VoiceOrb(
              state: VoiceOrbState.processing,
              size: 160,
              semanticLabel: 'Voice orb processing ingredients',
            ),
            const SizedBox(height: AppSpacing.md),
            SectionHeader(
              title: state is VoiceInputExtracting
                  ? 'Extracting ingredients...'
                  : 'Saving to kitchen...',
              subtitle: 'Analyzing your food items and expiry phrases.',
            ),
            const SizedBox(height: AppSpacing.xl),
            const LoadingSkeletonList(count: 3),
          ],
        ),
      );
    }

    if (state is VoiceInputConfirming) {
      return _buildConfirmationView(context, state);
    }

    if (state is VoiceInputError) {
      return ErrorState(
        message: state.message,
        retryLabel: 'Try again',
        onRetry: () {
          if (state.transcript.isNotEmpty) {
            _transcriptController.text = state.transcript;
            context
                .read<VoiceInputBloc>()
                .add(TranscriptChanged(state.transcript));
          } else {
            context.read<VoiceInputBloc>().add(const ResetToIdle());
          }
        },
      );
    }

    // Default: Idle, Listening, or Editing
    return _buildVoiceInputView(context, state);
  }

  Widget _buildPermissionDeniedView(BuildContext context, bool isPermanent) {
    return Center(
      child: EmptyState(
        icon: Icons.mic_off_outlined,
        title: 'Microphone permission needed',
        message: isPermanent
            ? 'Microphone access is permanently denied. You can grant access in device settings or type your ingredients below.'
            : 'RescueRecipe uses your microphone to transcribe spoken ingredients. You can also type them directly.',
        actionLabel: isPermanent ? 'Open settings' : 'Grant permission',
        onAction: () async {
          if (isPermanent) {
            await openAppSettings();
          } else {
            if (context.mounted) {
              context.read<VoiceInputBloc>().add(const StartListening());
            }
          }
        },
      ),
    );
  }

  static const List<String> _exampleChips = [
    '3 tomatoes',
    '2 onions',
    '1 bunch spinach',
    'Expiring tomorrow',
  ];

  void _appendExample(String phrase) {
    final current = _transcriptController.text.trim();
    final updated = current.isEmpty ? phrase : '$current, $phrase';
    _transcriptController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
    );
    context.read<VoiceInputBloc>().add(TranscriptChanged(updated));
  }

  Widget _buildVoiceInputView(BuildContext context, VoiceInputState state) {
    final bool isListening = state is VoiceInputListening;
    final double soundLevel = isListening ? state.soundLevel : 0.0;
    final String liveTranscript =
        isListening ? state.transcript : _transcriptController.text;
    final bool hasTranscript = _transcriptController.text.trim().isNotEmpty ||
        (state is VoiceInputEditing && state.transcript.trim().isNotEmpty);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          VoiceOrb(
            state: isListening ? VoiceOrbState.listening : VoiceOrbState.idle,
            active: isListening,
            level: soundLevel,
            semanticLabel: isListening
                ? 'Voice orb recording, sound level ${(soundLevel * 100).toInt()}%'
                : 'Voice orb idle',
          ),
          const SizedBox(height: AppSpacing.sm),
          _buildLanguageChipRow(context),
          const SizedBox(height: AppSpacing.sm),
          Text(
            isListening ? 'Listening...' : 'Tap the microphone to speak',
            style: context.text.titleMedium?.copyWith(
              color: isListening ? AppColors.orange : context.colors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (!isListening)
            AppButton(
              label: 'Start speaking',
              icon: Icons.mic,
              variant: AppButtonVariant.filled,
              onPressed: () {
                HapticFeedback.lightImpact();
                final prefs = context.read<SettingsCubit>().state.preferences;
                final isAuto = prefs.voiceInputLanguage == VoiceInputLanguage.auto;
                final locale = prefs.voiceInputLanguage == VoiceInputLanguage.tamil
                    ? 'ta_IN'
                    : (prefs.voiceInputLanguage == VoiceInputLanguage.hindi
                        ? 'hi_IN'
                        : _currentLocale);
                context.read<VoiceInputBloc>().add(StartListening(
                      localeId: locale,
                      isAutoMode: isAuto,
                    ));
              },
            )
          else
            AppButton(
              label: 'Done speaking',
              icon: Icons.stop,
              variant: AppButtonVariant.filled,
              onPressed: () {
                HapticFeedback.lightImpact();
                context.read<VoiceInputBloc>().add(const StopListening());
              },
            ),
          const SizedBox(height: AppSpacing.lg),

          // Transcript card with 20px side margins, readable line height,
          // live words, and separate example ingredient chips
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        isListening ? Icons.record_voice_over : Icons.edit_note,
                        size: AppSizes.iconSm,
                        color: context.colors.secondary,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          isListening ? 'Live transcript' : 'Transcript (editable)',
                          style: context.text.labelLarge?.copyWith(
                            color: context.colors.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (isListening)
                    AnimatedSize(
                      duration: AppDurations.fast,
                      alignment: Alignment.topLeft,
                      child: Text(
                        liveTranscript.isEmpty
                            ? 'Listening for ingredients...'
                            : liveTranscript,
                        style: context.text.bodyLarge?.copyWith(
                          height: 1.5,
                          color: liveTranscript.isEmpty
                              ? context.colors.onSurfaceVariant
                              : context.colors.onSurface,
                        ),
                      ),
                    )
                  else
                    TextFormField(
                      controller: _transcriptController,
                      maxLines: 4,
                      style: context.text.bodyLarge?.copyWith(height: 1.5),
                      decoration: const InputDecoration(
                        hintText: 'Speak or type ingredients...',
                      ),
                      onChanged: (text) {
                        context
                            .read<VoiceInputBloc>()
                            .add(TranscriptChanged(text));
                      },
                    ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Try saying:',
                    style: context.text.labelSmall?.copyWith(
                      color: context.colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: _exampleChips.map((phrase) {
                      return ActionChip(
                        label: Text(phrase),
                        labelStyle: context.text.labelSmall,
                        side: BorderSide(color: context.tokens.hairline),
                        onPressed: isListening ? null : () => _appendExample(phrase),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (!isListening && hasTranscript)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: AppButton(
                label: 'Find ingredients',
                icon: Icons.auto_awesome,
                variant: AppButtonVariant.filled,
                expand: true,
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  context.read<VoiceInputBloc>().add(const SubmitTranscript());
                },
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Center(child: ExpiryDisclaimer()),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationView(
      BuildContext context, VoiceInputConfirming state) {
    final text = context.text;
    final scheme = context.colors;

    if (state.items.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Icons.search_off_outlined,
          title: "I didn't catch any ingredients",
          message:
              'No food ingredients were found in your transcript. Try speaking again or edit your text.',
          actionLabel: 'Try again',
          onAction: () {
            context
                .read<VoiceInputBloc>()
                .add(TranscriptChanged(state.originalTranscript));
          },
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Review ingredients',
                        style: text.titleLarge,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Found ${state.items.length} ${state.items.length == 1 ? "item" : "items"}.',
                      style: text.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  state.source.label,
                  style: text.labelSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // Detected ingredients animate in as image chips
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (int i = 0; i < state.items.length; i++)
                StaggeredEntry(
                  index: i,
                  child: Chip(
                    avatar: IngredientVisual(name: state.items[i].name, size: 22),
                    label: Text(
                      state.items[i].quantity != null
                          ? '${state.items[i].quantity!.toStringAsFixed(state.items[i].quantity! % 1 == 0 ? 0 : 1)} ${state.items[i].name}'
                          : state.items[i].name,
                      style: text.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    side: BorderSide(color: context.tokens.hairline),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          for (int i = 0; i < state.items.length; i++) ...[
            ExtractedIngredientTile(
              item: state.items[i],
              onTap: () => _onEditItem(i, state.items[i]),
              onDelete: () {
                HapticFeedback.mediumImpact();
                context.read<VoiceInputBloc>().add(RemoveExtractedItem(i));
              },
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          // Live instant recipes strip
          _buildInstantRecipeStrip(context, state.items),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Need to fix something? Say or type a correction:',
                  style: text.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _correctionController,
                        decoration: const InputDecoration(
                          hintText: 'e.g. "actually I don\'t have onions"',
                          isDense: true,
                        ),
                        onFieldSubmitted: (val) {
                          if (val.trim().isNotEmpty) {
                            context
                                .read<VoiceInputBloc>()
                                .add(ApplyCorrectionText(val.trim()));
                            _correctionController.clear();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton(
                      icon: const Icon(Icons.send),
                      color: AppColors.orange,
                      tooltip: 'Apply correction',
                      onPressed: () {
                        final val = _correctionController.text.trim();
                        if (val.isNotEmpty) {
                          context
                              .read<VoiceInputBloc>()
                              .add(ApplyCorrectionText(val));
                          _correctionController.clear();
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Save and see recipes',
            icon: Icons.check,
            variant: AppButtonVariant.filled,
            expand: true,
            onPressed: () {
              if (_isConfirming) return;
              _isConfirming = true;
              HapticFeedback.mediumImpact();
              context
                  .read<VoiceInputBloc>()
                  .add(const ConfirmAllIngredients());
            },
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Try again',
            icon: Icons.refresh,
            variant: AppButtonVariant.text,
            expand: true,
            onPressed: () {
              context.read<VoiceInputBloc>().add(const ResetToIdle());
            },
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Center(child: ExpiryDisclaimer()),
          ),
        ],
      ),
    );
  }
}
