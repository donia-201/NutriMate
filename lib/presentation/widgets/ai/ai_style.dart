import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';

/// Shared look of the NutriAI screens.
/// Every color comes from the app theme, so light and dark mode both work.
class AiStyle {
  AiStyle._();

  static const double cardRadius = AppTheme.cardRadius;
  static const double innerRadius = 16;
  static const double pagePadding = 24;
  static const double gap = 10;

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// White card on the cream background.
  static BoxDecoration card(BuildContext context) {
    return BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(cardRadius),
    );
  }

  /// Soft sage background: notice banner, score circle, "View Recipe" button.
  static Color sageTint(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Color.alphaBlend(colors.primary.withValues(alpha: 0.2), colors.surface);
  }

  /// Strong sage: protein bar and the main action button.
  static Color sage(BuildContext context) =>
      _isDark(context) ? AppColors.darkAccent : AppColors.buttonGreen;

  /// Text and icons placed on top of [sage].
  static Color onSage(BuildContext context) =>
      _isDark(context) ? AppColors.darkTextOnAccent : AppColors.buttonText;

  /// Lighter sage: carbs bar.
  static Color sageSoft(BuildContext context) {
    return Color.alphaBlend(
      sage(context).withValues(alpha: 0.75),
      Theme.of(context).colorScheme.surface,
    );
  }

  /// Tan used for the fat bar and a saved (filled) heart.
  static const Color heart = AppColors.heart;

  /// Slightly softer than the title color, for paragraphs.
  static Color bodyText(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.85);
}
