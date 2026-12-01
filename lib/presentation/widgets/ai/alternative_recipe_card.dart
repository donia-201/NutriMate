import 'package:flutter/material.dart';

import '../../../data/models/healthy_alternative.dart';
import 'ai_style.dart';

String _recipeMeta(HealthyAlternative alternative) {
  final recipe = alternative.recipe;

  return [recipe.category, recipe.area]
      .whereType<String>()
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .join(' - ');
}

Widget _imagePlaceholder(BuildContext context, double width, double height) {
  final colors = Theme.of(context).colorScheme;

  return Container(
    height: height,
    width: width,
    color: colors.surfaceContainerHighest,
    child: Icon(
      Icons.restaurant_outlined,
      color: colors.onSurfaceVariant,
      size: 28,
    ),
  );
}

Widget _recipeThumb(BuildContext context, String? url, {required double size}) {
  if (url == null || url.isEmpty) {
    return _imagePlaceholder(context, size, size);
  }

  return Image.network(
    url,
    height: size,
    width: size,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => _imagePlaceholder(context, size, size),
  );
}

class AlternativeRecipeCard extends StatelessWidget {
  final HealthyAlternative alternative;
  final bool isSaved;
  final VoidCallback onToggleSaved;
  final VoidCallback onViewRecipe;

  const AlternativeRecipeCard({
    super.key,
    required this.alternative,
    required this.isSaved,
    required this.onToggleSaved,
    required this.onViewRecipe,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final recipe = alternative.recipe;
    final meta = _recipeMeta(alternative);
    final calories = recipe.nutrition?.calories;
    final reason = alternative.reason.trim();

    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(AiStyle.innerRadius)),
    );
    const buttonTextStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: AiStyle.card(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: _recipeThumb(context, recipe.imageUrl, size: 64),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        recipe.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (calories != null) ...[
                        Text(
                          'Estimated per serving',
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${calories.round()} kcal / serving',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurface,
                          ),
                        ),
                      ] else if (meta.isNotEmpty)
                        Text(
                          meta,
                          style: TextStyle(
                            fontSize: 11,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onToggleSaved,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      isSaved ? Icons.favorite : Icons.favorite_border,
                      size: 22,
                      color: isSaved ? AiStyle.heart : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              reason,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: onViewRecipe,
                  style: TextButton.styleFrom(
                    backgroundColor: AiStyle.sageTint(context),
                    foregroundColor: colors.onSurface,
                    minimumSize: const Size(0, 46),
                    padding: EdgeInsets.zero,
                    shape: buttonShape,
                  ),
                  child: const Text('View Recipe', style: buttonTextStyle),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: onToggleSaved,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surface,
                    foregroundColor: colors.onSurface,
                    side: BorderSide(color: colors.outline),
                    minimumSize: const Size(0, 46),
                    padding: EdgeInsets.zero,
                    shape: buttonShape,
                  ),
                  child: Text(
                    isSaved ? 'Saved' : 'Save',
                    style: buttonTextStyle,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
