import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/constants/app_strings.dart';
import 'l10n/app_localizations.dart';
import 'core/di/injection.dart';
import 'core/theme/app_theme.dart';
import 'features/ingredients/presentation/cubit/inventory_cubit.dart';
import 'features/insights/presentation/cubit/insights_cubit.dart';
import 'features/notifications/domain/services/notification_scheduler.dart';
import 'features/recipes/presentation/bloc/recipes_bloc.dart';
import 'features/recipes/presentation/bloc/recipes_event.dart';
import 'features/recipes/presentation/cubit/rescue_suggestions_cubit.dart';
import 'features/settings/presentation/cubit/settings_cubit.dart';
import 'features/settings/presentation/cubit/settings_state.dart';
import 'features/shell/presentation/cubit/navigation_cubit.dart';
import 'features/shell/presentation/pages/splash_page.dart';
import 'features/shopping/presentation/cubit/shopping_cubit.dart';
import 'features/voice/presentation/bloc/voice_input_bloc.dart';

class RescueRecipeApp extends StatefulWidget {
  final Widget? home;
  const RescueRecipeApp({super.key, this.home});

  @override
  State<RescueRecipeApp> createState() => _RescueRecipeAppState();
}

class _RescueRecipeAppState extends State<RescueRecipeApp> {
  @override
  void initState() {
    super.initState();
    _initNotifications();
  }

  Future<void> _initNotifications() async {
    if (sl.isRegistered<NotificationScheduler>()) {
      await sl<NotificationScheduler>().init(
        onSelectNotification: (payload) {
          if (sl.isRegistered<NavigationCubit>()) {
            sl<NavigationCubit>().select(NavTab.recipes);
            if (payload != null && payload.isNotEmpty && sl.isRegistered<RecipesBloc>()) {
              sl<RecipesBloc>().add(ApplyRecipeFilter(focusIngredient: payload));
            }
          }
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<NavigationCubit>(
          create: (_) => sl<NavigationCubit>(),
        ),
        BlocProvider<SettingsCubit>(
          create: (_) => sl<SettingsCubit>()..loadSettings(),
        ),
        BlocProvider<InventoryCubit>(
          create: (_) => sl<InventoryCubit>()..loadIngredients(),
        ),
        BlocProvider<VoiceInputBloc>(
          create: (_) => sl<VoiceInputBloc>(),
        ),
        BlocProvider<RecipesBloc>(
          create: (_) => sl<RecipesBloc>()..add(const LoadRecipes()),
        ),
        BlocProvider<RescueSuggestionsCubit>.value(
          value: sl<RescueSuggestionsCubit>(),
        ),
        BlocProvider<InsightsCubit>(
          create: (_) => sl<InsightsCubit>()..loadInsights(),
        ),
        BlocProvider<ShoppingCubit>(
          create: (_) => sl<ShoppingCubit>(),
        ),
      ],
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, settingsState) {
          final themeMode = settingsState.status == SettingsStatus.loaded
              ? settingsState.preferences.themeMode
              : ThemeMode.light;
          final locale = settingsState.preferences.appLanguage.locale;

          return MaterialApp(
            title: AppStrings.appName,
            debugShowCheckedModeBanner: false,
            locale: locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.light(locale: locale),
            darkTheme: AppTheme.dark(locale: locale),
            themeMode: themeMode,
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              final clampedScale = mq.textScaler.scale(1.0).clamp(0.9, 1.2);
              return MediaQuery(
                data: mq.copyWith(textScaler: TextScaler.linear(clampedScale)),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: widget.home ?? const SplashPage(),
          );
        },
      ),
    );
  }
}
