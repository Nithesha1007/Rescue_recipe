import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_page_scaffold.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../cubit/settings_cubit.dart';

class EstimatesSubPage extends StatefulWidget {
  const EstimatesSubPage({super.key});

  @override
  State<EstimatesSubPage> createState() => _EstimatesSubPageState();
}

class _EstimatesSubPageState extends State<EstimatesSubPage> {
  late final TextEditingController _valController;

  static const List<String> _currencies = ['₹', '\$', '€', '£', '¥'];

  @override
  void initState() {
    super.initState();
    final prefs = context.read<SettingsCubit>().state.preferences;
    _valController = TextEditingController(
      text: prefs.customItemValue != null ? prefs.customItemValue!.toStringAsFixed(0) : '',
    );
  }

  @override
  void dispose() {
    _valController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<SettingsCubit>().state.preferences;
    final cubit = context.read<SettingsCubit>();

    return AppPageScaffold(
      title: 'Estimates & Currency',
      body: SingleChildScrollView(
        child: Column(
          children: [
            SettingsSection(
              title: 'Currency',
              children: [
                SettingsTile(
                  icon: Icons.currency_exchange_rounded,
                  title: 'Preferred Currency',
                  subtitle: 'Displayed across Impact and savings cards',
                  bottomControl: Wrap(
                    spacing: AppSpacing.xs,
                    children: _currencies.map((c) {
                      final isSelected = prefs.currencySymbol == c;
                      return ChoiceChip(
                        label: Text(c, style: const TextStyle(fontWeight: FontWeight.bold)),
                        selected: isSelected,
                        selectedColor: AppColors.orange,
                        onSelected: (val) {
                          if (val) cubit.updatePreferences(prefs.copyWith(currencySymbol: c));
                        },
                      );
                    }).toList(),
                  ),
                ),
                SettingsTile(
                  icon: Icons.price_change_outlined,
                  title: 'Default Value per Item (${prefs.currencySymbol})',
                  subtitle: 'Used when an ingredient has no catalog price',
                  bottomControl: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _valController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            hintText: 'e.g. 50 (leave empty for catalog)',
                            prefixText: '${prefs.currencySymbol} ',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      AppButton(
                        label: 'Save',
                        variant: AppButtonVariant.filled,
                        onPressed: () {
                          final val = double.tryParse(_valController.text.trim());
                          cubit.updatePreferences(prefs.copyWith(
                            customItemValue: () => val,
                          ));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Custom item value saved!')),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
