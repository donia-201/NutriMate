import 'package:flutter/material.dart';

import '../../data/models/meal_model.dart';
import '../widgets/ai/ai_style.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/meal_video_player.dart';
import '../widgets/screen_app_bar.dart';

class CookingDetailsPage extends StatefulWidget {
  final MealModel meal;

  const CookingDetailsPage({super.key, required this.meal});

  @override
  State<CookingDetailsPage> createState() => _CookingDetailsPageState();
}

class _CookingDetailsPageState extends State<CookingDetailsPage> {
  /// How many ingredients and steps show before "See all".
  static const int _previewCount = 3;

  late final List<String> _steps = _buildSteps();
  late final String? _videoId = MealVideoPlayer.idFromUrl(
    widget.meal.strYoutube,
  );

  final Set<int> _expandedSteps = {};
  bool _showAllIngredients = false;
  bool _showAllSteps = false;

  // ---------------------------------------------------------------------------
  // Data
  // ---------------------------------------------------------------------------

  List<String> _buildSteps() {
    final text = (widget.meal.strInstructions ?? '').trim();
    if (text.isEmpty) return const [];

    var lines = text
        .split(RegExp(r'\r?\n+'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    if (lines.length <= 1) {
      lines = text
          .split(RegExp(r'(?<=[.!?])\s+'))
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
    }

    // TheMealDB often has lines such as "STEP 1" on their own. The screen
    // already numbers the steps, so those label lines are dropped.
    final steps = <String>[];

    for (var i = 0; i < lines.length; i++) {
      final isLabel = RegExp(
        r'^(step\s*)?\d+[.):]?$',
        caseSensitive: false,
      ).hasMatch(lines[i]);

      if (isLabel && i + 1 < lines.length) continue;
      steps.add(lines[i]);
    }

    return steps.isEmpty ? lines : steps;
  }

  String _stepTitle(String step) {
    final cleaned = step.replaceAll(RegExp(r'^\d+[.)]?\s*'), '').trim();
    final words = cleaned.split(RegExp(r'\s+'));
    return words.take(5).join(' ').replaceAll(RegExp(r'[.,;:]+$'), '');
  }

  String _ingredientImageUrl(String name) {
    return 'https://www.themealdb.com/images/ingredients/'
        '${Uri.encodeComponent(name)}-Small.png';
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ingredients = widget.meal.ingredients;

    final visibleIngredients = _showAllIngredients
        ? ingredients
        : ingredients.take(_previewCount).toList();

    final visibleStepCount = _showAllSteps
        ? _steps.length
        : (_steps.length < _previewCount ? _steps.length : _previewCount);

    return Scaffold(
      appBar: ScreenAppBar(
        title: "Let's get cooking",
        subtitle: widget.meal.strMeal,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AiStyle.pagePadding,
          8,
          AiStyle.pagePadding,
          24,
        ),
        children: [
          _sectionHeader(colors, 'Ingredients', trailing: '1 serving'),
          const SizedBox(height: 10),
          if (ingredients.isEmpty)
            _emptyCard(
              colors,
              'Ingredient details are not available for this recipe.',
            )
          else ...[
            ...visibleIngredients.map((item) => _ingredientTile(colors, item)),
            if (ingredients.length > _previewCount)
              _toggleButton(
                colors,
                expanded: _showAllIngredients,
                total: ingredients.length,
                onTap: () => setState(
                  () => _showAllIngredients = !_showAllIngredients,
                ),
              ),
          ],
          const SizedBox(height: 14),
          _sectionHeader(colors, 'Instructions'),
          const SizedBox(height: 10),
          if (_steps.isEmpty)
            _emptyCard(
              colors,
              'Cooking instructions are not available for this recipe.',
            )
          else ...[
            for (var i = 0; i < visibleStepCount; i++) _stepTile(colors, i),
            if (_steps.length > _previewCount)
              _toggleButton(
                colors,
                expanded: _showAllSteps,
                total: _steps.length,
                onTap: () => setState(() => _showAllSteps = !_showAllSteps),
              ),
          ],
        ],
      ),
      bottomNavigationBar: BottomNavBar(
        currentIndex: 0,
        onTap: (_) {
          Navigator.maybePop(context);
        },
      ),
    );
  }

  Widget _sectionHeader(ColorScheme colors, String title, {String? trailing}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
        if (trailing != null)
          Text(
            trailing,
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
      ],
    );
  }

  Widget _ingredientTile(ColorScheme colors, MealIngredient ingredient) {
    final placeholder = Container(
      width: 32,
      height: 32,
      color: colors.surfaceContainerHighest,
      child: Icon(Icons.restaurant, size: 16, color: colors.onSurfaceVariant),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          ClipOval(
            child: Image.network(
              _ingredientImageUrl(ingredient.name),
              width: 32,
              height: 32,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ingredient.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            ingredient.measure,
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _stepTile(ColorScheme colors, int index) {
    final expanded = _expandedSteps.contains(index);
    final step = _steps[index];
    final number = index + 1;
    final title = _stepTitle(step);
    final radius = BorderRadius.circular(expanded ? 24 : 22);

    return Padding(
      padding: EdgeInsets.only(bottom: expanded ? 12 : 6),
      child: Material(
        color: colors.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => setState(() {
            if (expanded) {
              _expandedSteps.remove(index);
            } else {
              _expandedSteps.add(index);
            }
          }),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, expanded ? 14 : 10, 16, expanded ? 16 : 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          expanded ? '$number · $title' : '$number  $title',
                          maxLines: expanded ? 3 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        expanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 24,
                        color: colors.onSurface,
                      ),
                    ],
                  ),
                  if (expanded) ...[
                    const SizedBox(height: 12),
                    // TheMealDB has one video for the whole recipe and no
                    // timestamps, so it is placed in the first step.
                    if (index == 0 && _videoId != null) ...[
                      MealVideoPlayer(videoId: _videoId!),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      step,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: AiStyle.bodyText(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggleButton(
    ColorScheme colors, {
    required bool expanded,
    required int total,
    required VoidCallback onTap,
  }) {
    return Center(
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: colors.onSurface,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              expanded ? 'Show less' : 'See all ($total)',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 4),
            Icon(
              expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyCard(ColorScheme colors, String message) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: AiStyle.card(context),
        child: Text(
          message,
          style: TextStyle(fontSize: 13, color: colors.onSurfaceVariant),
        ),
      );
}
