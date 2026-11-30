import 'package:flutter/material.dart';

import '../l10n/l10n_extensions.dart';
import '../theme/app_theme.dart';

/// Permanent expiry note shown on every main screen.
class ExpiryDisclaimer extends StatelessWidget {
  const ExpiryDisclaimer({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline,
          size: AppSizes.iconSm,
          color: scheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            context.l10n.expiryDisclaimer,
            style:
                AppTypography.cardFine.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
