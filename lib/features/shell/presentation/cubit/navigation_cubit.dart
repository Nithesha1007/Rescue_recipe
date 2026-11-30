import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../l10n/app_localizations.dart';

enum NavTab {
  home('Home', 'Home', Icons.home_outlined, Icons.home),
  kitchen('Kitchen', 'My Kitchen', Icons.kitchen_outlined, Icons.kitchen),
  recipes(
    'Recipes',
    'Recipes',
    Icons.restaurant_menu_outlined,
    Icons.restaurant_menu,
  ),
  insights('Insights', 'Insights', Icons.insights_outlined, Icons.insights),
  profile('Profile', 'Profile', Icons.person_outline, Icons.person);

  const NavTab(this.shortLabel, this.label, this.icon, this.selectedIcon);

  /// Short label for the bottom bar (fits at 320dp).
  final String shortLabel;

  /// Full label for the rail, tooltips and screen titles.
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  String localizedShortLabel(AppLocalizations l10n) => switch (this) {
        NavTab.home => l10n.navHome,
        NavTab.kitchen => l10n.navKitchen,
        NavTab.recipes => l10n.navRecipes,
        NavTab.insights => l10n.navInsights,
        NavTab.profile => l10n.navProfile,
      };

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        NavTab.home => l10n.navHome,
        NavTab.kitchen => l10n.navKitchenFull,
        NavTab.recipes => l10n.navRecipes,
        NavTab.insights => l10n.navInsights,
        NavTab.profile => l10n.navProfile,
      };
}

class NavigationCubit extends Cubit<NavTab> {
  NavigationCubit() : super(NavTab.home);

  void select(NavTab tab) => emit(tab);

  void selectIndex(int index) => emit(NavTab.values[index]);
}
