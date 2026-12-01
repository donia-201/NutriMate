import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';

class AiStyle {
  AiStyle._();

  static const double cardRadius = AppTheme.cardRadius;
  static const double innerRadius = 16;
  static const double pagePadding = 24;
  static const double gap = 10;

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static BoxDecoration card(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(cardRadius),
    );
  }

  static Color sageTint(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Color.alphaBlend(
      colors.primary.withValues(alpha: 0.2),
      colors.surface,
    );
  }

  static Color sage(BuildContext context) =>
      _isDark(context) ? AppColors.darkAccent : AppColors.buttonGreen;

  static Color onSage(BuildContext context) =>
      _isDark(context) ? AppColors.darkTextOnAccent : AppColors.buttonText;

  static Color sageSoft(BuildContext context) {
    return Color.alphaBlend(
      sage(context).withValues(alpha: 0.75),
      Theme.of(context).colorScheme.surface,
    );
  }

  static const Color heart = AppColors.heart;

  static Color bodyText(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.85);
}
