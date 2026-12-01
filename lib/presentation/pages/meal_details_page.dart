import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_widgets.dart';
import '../../core/guest_guard.dart';
import '../../core/network/ai_api_config.dart';
import '../../core/network/dio_client.dart';
import '../../data/dataresource/ai_remote_darasource.dart';
import '../../data/dataresource/local_database_service.dart';
import '../../data/dataresource/meal_api_services.dart';
import '../../data/models/meal_model.dart';
import '../../data/models/nutrition_model.dart';
import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/nutrition_repository.dart';
import '../cubit/ai_chat_cubit.dart';
import '../cubit/favorites_cubit.dart';
import '../cubit/favorites_state.dart';
import '../cubit/meal_log_session.dart';
import '../cubit/search_cubit.dart';
import '../widgets/ai/ai_style.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/screen_app_bar.dart';
import 'add_to_planner_sheet.dart';
import '../cubit/planner_cubit.dart';
import 'ai_assistant_page.dart';
import 'cooking_details_page.dart';
import 'log_meal_flow_pages.dart';

class MealDetailsPage extends StatefulWidget {
  final MealModel meal;
  final MealLogSession? logSession;

  const MealDetailsPage({super.key, required this.meal, this.logSession});

  @override
  State<MealDetailsPage> createState() => _MealDetailsPageState();
}

class _MealDetailsPageState extends State<MealDetailsPage> {
  final MealApiService _api = MealApiService();
  final NutritionRepository _nutritionRepository = NutritionRepository();
  final LocalDatabaseService _database = LocalDatabaseService.instance;

  late MealModel _meal;
  NutritionModel? _nutrition;
  bool _isLoading = true;
  bool _isNutritionLoading = false;
  bool _isSavingFavorite = false;
  bool _isLogging = false;
  String? _error;
  String? _detailsNotice;

  /// Favorites live in [FavoritesCubit]. The details body is wrapped in a
  /// BlocBuilder, so this is read again whenever the favorites change.
  bool get _isFavorite =>
      context.read<FavoritesCubit>().isFavorite(_meal.idMeal);

  @override
  void initState() {
    super.initState();
    _meal = widget.meal;
    _loadMeal();
  }

  Future<void> _loadMeal() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _detailsNotice = null;
    });

    try {
      if (!_meal.detailsLoaded || _meal.ingredients.isEmpty) {
        try {
          final details = await _api.getMealById(_meal.idMeal);
          if (details != null) {
            _meal = _meal.mergeDetails(details);
            await _database.cacheMeals([_meal]);
          } else {
            _detailsNotice = 'Some recipe details could not be loaded.';
          }
        } catch (_) {
          _detailsNotice =
              'Some recipe details could not be loaded. Check your connection and retry.';
        }
      }

      // Show the recipe right away; nutrition is an estimate that can take a
      // few seconds, so it loads on its own and fills the card when ready.
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isNutritionLoading = _meal.ingredients.isNotEmpty;
      });
      if (_meal.ingredients.isNotEmpty) {
        unawaited(_loadNutrition());
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadNutrition() async {
    NutritionModel? nutrition;
    try {
      nutrition = await _nutritionRepository.calculateMealNutrition(
        _meal.ingredients,
      );
    } catch (_) {
      // Nutrition is an estimate and may be unavailable for some ingredients.
    }
    if (!mounted) return;
    setState(() {
      _nutrition = nutrition;
      _isNutritionLoading = false;
    });
  }

  Future<void> _toggleFavorite() async {
    if (_isSavingFavorite) return;
    setState(() => _isSavingFavorite = true);
    try {
      final favorites = context.read<FavoritesCubit>();
      final isFavorite = favorites.isFavorite(_meal.idMeal);
      if (isFavorite) {
        final confirmed = await showActionConfirmationDialog(
          context,
          title: 'Remove from favorites?',
          message: 'Remove ${_meal.strMeal} from your favorites?',
          confirmLabel: 'Remove',
          icon: Icons.favorite_border,
          accentColor: Theme.of(context).colorScheme.error,
        );
        if (!confirmed || !mounted) {
          if (mounted) setState(() => _isSavingFavorite = false);
          return;
        }
      }

      final ok = await favorites.toggle(_meal);
      if (!mounted) return;
      if (!ok) {
        setState(() => _isSavingFavorite = false);
        _message(
          favorites.state.errorMessage ??
              'Could not update favorites. Please try again.',
        );
        return;
      }
      setState(() {
        _isSavingFavorite = false;
      });
      _message(
        favorites.isFavorite(_meal.idMeal)
            ? 'Added to your favorites.'
            : 'Removed from favorites.',
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSavingFavorite = false);
      _message('Could not update favorites. Please try again.');
    }
  }

  Future<void> _logAsEaten() async {
    if (_isLogging) return;
    if (!await requireSignedIn(context, feature: 'Logging meals')) return;
    if (!mounted) return;

    final tappedAt = DateTime.now();

    // جاية من شاشة Log meal: رجّعي الميل للشاشة اللي فاتت وهي هتضيفها
    if (widget.logSession != null) {
      Navigator.of(context).pop(
        StagedMealEntry(meal: _meal, nutrition: _nutrition, eatenAt: tappedAt),
      );
      return;
    }

    final session = MealLogSession();
    session.stageMeal(_meal, nutrition: _nutrition, eatenAt: tappedAt);
    setState(() => _isLogging = true);
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider(
            create: (_) => SearchCubit(),
            child: LogMealPage(session: session),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _message('Could not open meal logging. Please try again.');
    } finally {
      session.dispose();
      if (mounted) setState(() => _isLogging = false);
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String get _aiMealDescription {
    final ingredientText = _meal.ingredients
        .map((ingredient) => '${ingredient.measure}${ingredient.name}'.trim())
        .join(', ');
    return ingredientText.isEmpty
        ? _meal.strMeal
        : '${_meal.strMeal}. Ingredients: $ingredientText';
  }

  void _openHealthierAlternatives() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (_) {
            final aiDioClient = DioClient(
              baseUrl: AiApiConfig.baseUrl.isEmpty
                  ? 'https://invalid.invalid/'
                  : AiApiConfig.baseUrl,
            );
            final mealApiService = MealApiService();
            final dataSource = AiRemoteDataSource(
              aiDioClient: aiDioClient,
              mealApiService: mealApiService,
            );
            return AiChatCubit(
              repository: AiRepository(dataSource: dataSource),
            );
          },
          child: AiAssistantPage(
            initialMealDescription: _aiMealDescription,
            initialMode: AiAssistantMode.mealAnalysis,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _api.dispose();
    _nutritionRepository.dispose();
    super.dispose();
  }

  // Hero image height and how far the title card overlaps its bottom edge.
  static const double _heroImageHeight = 180;
  static const double _heroOverlap = 48;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: const ScreenAppBar(title: 'Recipe'),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _buildError(colors)
          : BlocBuilder<FavoritesCubit, FavoritesState>(
              builder: (context, _) => _buildDetails(colors),
            ),
      bottomNavigationBar: BottomNavBar(
        currentIndex: 0,
        onTap: (index) => BottomNavBar.goToTab(context, index),
      ),
    );
  }

  Widget _buildError(ColorScheme colors) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.restaurant_menu, size: 42),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _loadMeal,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );

  Widget _buildDetails(ColorScheme colors) {
    final meta = [
      _meal.strCategory ?? 'Recipe',
      _meal.strArea ?? 'International',
      if (_nutrition?.scope == 'per_serving') '1 serving',
    ].join(' · ');

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AiStyle.pagePadding,
        8,
        AiStyle.pagePadding,
        28,
      ),
      children: [
        _hero(colors, meta),
        const SizedBox(height: 12),
        if (_detailsNotice != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _detailsNotice!,
              style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
            ),
          ),
        _nutritionCard(colors),
        const SizedBox(height: 14),
        _recipeDetailsButton(),
        const SizedBox(height: 10),
        _plannerButton(),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _outlinedAction(
                colors,
                label: _isFavorite
                    ? 'Remove from Favorites'
                    : 'Add to Favorites',
                onPressed: _isSavingFavorite ? null : _toggleFavorite,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: _outlinedAction(
                colors,
                label: _isLogging ? 'Logging...' : 'Log as eaten',
                onPressed: _isLogging ? null : _logAsEaten,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _aiButton(colors),
      ],
    );
  }

  /// Photo with the title card overlapping its bottom edge.
  Widget _hero(ColorScheme colors, String meta) {
    Widget placeholder() => Container(
      height: _heroImageHeight,
      color: colors.surfaceContainerHighest,
      child: const Icon(Icons.restaurant, size: 54),
    );

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _meal.strMealThumb.isEmpty
                ? placeholder()
                : Image.network(
                    _meal.strMealThumb,
                    height: _heroImageHeight,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder(),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(
            top: _heroImageHeight - _heroOverlap,
            left: 12,
            right: 12,
          ),
          child: _titleCard(colors, meta),
        ),
      ],
    );
  }

  Widget _titleCard(ColorScheme colors, String meta) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AiStyle.cardRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _meal.strMeal,
                  style: TextStyle(
                    fontSize: 22,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  meta,
                  style: TextStyle(
                    fontSize: 12,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _isSavingFavorite ? null : _toggleFavorite,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                _isFavorite ? Icons.favorite : Icons.favorite_border,
                size: 28,
                color: _isFavorite ? AiStyle.heart : colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Main call to action: opens the ingredients / steps / video screen.
  /// The arrow sits at the side because the button opens a new screen.
  Widget _recipeDetailsButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CookingDetailsPage(meal: _meal)),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: AiStyle.sage(context),
          foregroundColor: AiStyle.onSage(context),
          elevation: 0,
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AiStyle.innerRadius),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'View Recipe Details',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _plannerButton() {
    return SizedBox(
      width: double.infinity,
      child: _outlinedAction(
        Theme.of(context).colorScheme,
        label: 'Add to Planner',
        onPressed: () async {
          final addedMeal = await showAddToPlannerSheet(
            context,
            _meal,
            cubit: context.read<PlannerCubit>(),
            calories: _nutrition?.calories?.round() ?? 0,
          );
          if (!mounted || addedMeal == null) return;
          final day = MaterialLocalizations.of(
            context,
          ).formatMediumDate(addedMeal.day);
          _message(
            '${_meal.strMeal} added to your planner for $day, ${addedMeal.slot}.',
          );
        },
      ),
    );
  }

  Widget _outlinedAction(
    ColorScheme colors, {
    required String label,
    required VoidCallback? onPressed,
  }) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        side: BorderSide(color: colors.outline),
        minimumSize: const Size(0, 47),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AiStyle.innerRadius),
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _aiButton(ColorScheme colors) {
    return SizedBox(
      width: double.infinity,
      child: TextButton(
        onPressed: _openHealthierAlternatives,
        style: TextButton.styleFrom(
          backgroundColor: AiStyle.sageTint(context),
          foregroundColor: colors.onSurface,
          minimumSize: const Size(0, 47),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AiStyle.innerRadius),
          ),
        ),
        child: const Text(
          'Make it healthier with AI',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _nutritionCard(ColorScheme colors) {
    final nutrition = _nutrition;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: AiStyle.card(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estimated • ${nutrition?.scope == 'per_serving' ? 'per serving' : 'whole recipe'}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          if (_isNutritionLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ),
            )
          else if (nutrition == null)
            Text(
              'Nutrition information is currently unavailable.',
              style: TextStyle(color: colors.onSurfaceVariant),
            )
          else
            Row(
              children: [
                _macro(colors, 'Calories', nutrition.calories, ''),
                _macro(colors, 'Protein', nutrition.protein, 'g'),
                _macro(colors, 'Carbs', nutrition.carbohydrates, 'g'),
                _macro(colors, 'Fat', nutrition.fat, 'g'),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            nutrition?.disclaimer ?? 'Recipe estimate, not a lab measurement.',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.4,
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// One ring with the value inside, the name and "Target not set" below.
  Widget _macro(ColorScheme colors, String label, double? value, String unit) {
    final display = value == null
        ? '-'
        : (value == value.roundToDouble()
              ? value.toStringAsFixed(0)
              : value.toStringAsFixed(1));

    return Expanded(
      child: Column(
        children: [
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AiStyle.sageTint(context), width: 5),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                child: Text(
                  '$display${value == null ? '' : unit}',
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: AiStyle.bodyText(context)),
          ),
          const SizedBox(height: 3),
          Text(
            'Target not set',
            style: TextStyle(fontSize: 8.5, color: colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
