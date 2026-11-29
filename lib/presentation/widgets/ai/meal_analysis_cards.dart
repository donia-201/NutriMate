import 'package:flutter/material.dart';

import '../../../data/models/nutrition_summary.dart';
import 'ai_style.dart';

/// Calories, macros and the macro split bar.
class NutritionCard extends StatelessWidget {
  final NutritionSummary nutrition;

  const NutritionCard({super.key, required this.nutrition});

  static String _number(double? value, {String unit = ''}) {
    if (value == null) return '--';
    return '${value.round()}$unit';
  }

  bool get _hasNutrition =>
      nutrition.calories != null ||
      nutrition.protein != null ||
      nutrition.carbohydrates != null ||
      nutrition.fat != null;

  Widget _stat(BuildContext context, String value, String label) {
    final colors = Theme.of(context).colorScheme;

    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// Three separate rounded bars, sized by grams of protein, carbs and fat.
  Widget _macroBar(BuildContext context) {
    final segments = <(double, Color)>[
      (nutrition.protein ?? 0, AiStyle.sage(context)),
      (nutrition.carbohydrates ?? 0, AiStyle.sageSoft(context)),
      (nutrition.fat ?? 0, AiStyle.heart),
    ].where((segment) => segment.$1 > 0).toList();

    if (segments.isEmpty) return const SizedBox.shrink();

    final children = <Widget>[];

    for (var i = 0; i < segments.length; i++) {
      if (i > 0) children.add(const SizedBox(width: 4));

      final flex = (segments[i].$1 * 100).round();

      children.add(
        Expanded(
          flex: flex < 1 ? 1 : flex,
          child: Container(
            height: 10,
            decoration: BoxDecoration(
              color: segments[i].$2,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final notes = <String>[
      if (nutrition.fiber != null) 'Fiber ${_number(nutrition.fiber)} g',
      if (nutrition.unresolvedIngredients.isNotEmpty)
        'Could not match: ${nutrition.unresolvedIngredients.join(', ')}',
      if (nutrition.missingNutrients.isNotEmpty)
        'Unavailable nutrients: ${nutrition.missingNutrients.join(', ')}',
    ];

    final footerStyle = TextStyle(
      fontSize: 10.5,
      height: 1.4,
      color: colors.onSurfaceVariant,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AiStyle.card(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estimated nutrition',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          if (_hasNutrition) ...[
            Row(
              children: [
                _stat(context, _number(nutrition.calories), 'kcal'),
                _stat(context, _number(nutrition.protein, unit: 'g'), 'Protein'),
                _stat(
                  context,
                  _number(nutrition.carbohydrates, unit: 'g'),
                  'Carbs',
                ),
                _stat(context, _number(nutrition.fat, unit: 'g'), 'Fat'),
              ],
            ),
            _macroBar(context),
            const SizedBox(height: 12),
            Text(
              'Per described meal · estimates depend on portions',
              style: footerStyle,
            ),
          ] else
            Text(
              'Nutrition values are not available for this meal.',
              style: TextStyle(
                fontSize: 13,
                color: colors.onSurfaceVariant,
              ),
            ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...notes.map(
              (note) => Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(note, style: footerStyle),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Health score circle (0-100) with a short assessment.
/// The API sends the balance score from 0 to 10.
class HealthScoreCard extends StatelessWidget {
  final double? balanceScore;
  final String assessment;

  const HealthScoreCard({
    super.key,
    required this.balanceScore,
    required this.assessment,
  });

  static String _headline(int score) {
    if (score >= 80) return 'A great choice';
    if (score >= 60) return 'A balanced start';
    if (score >= 40) return 'Room to improve';
    return 'Let’s rebalance';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    final hasScore = balanceScore != null;
    final score = hasScore ? (balanceScore!.clamp(0.0, 10.0) * 10).round() : 0;
    final text = assessment.trim();

    if (!hasScore && text.isEmpty) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AiStyle.card(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (hasScore) ...[
            Container(
              width: 75,
              height: 75,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AiStyle.sageTint(context),
                shape: BoxShape.circle,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$score',
                    style: TextStyle(
                      fontSize: 26,
                      height: 1.1,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  Text(
                    '/100',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hasScore ? _headline(score) : 'Assessment',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                if (hasScore || text.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    hasScore
                        ? (text.isEmpty ? 'Health score' : 'Health score · $text')
                        : text,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.45,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Practical tips returned by the AI, written as one short paragraph.
class TipsCard extends StatelessWidget {
  final List<String> tips;

  const TipsCard({super.key, required this.tips});

  static String _paragraph(List<String> tips) {
    return tips
        .map((tip) => tip.trim())
        .where((tip) => tip.isNotEmpty)
        .map((tip) => RegExp(r'[.!?]$').hasMatch(tip) ? tip : '$tip.')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final paragraph = _paragraph(tips);

    if (paragraph.isEmpty) return const SizedBox.shrink();

    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: AiStyle.card(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Make your meal work harder',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            paragraph,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AiStyle.bodyText(context),
            ),
          ),
        ],
      ),
    );
  }
}
