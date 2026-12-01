import 'dart:async';
import 'dart:convert';

import '../../core/network/api_exception.dart';
import '../dataresource/local_database_service.dart';
import '../dataresource/nutrition_api_service.dart';
import '../models/meal_model.dart';
import '../models/nutrition_model.dart';

class NutritionRepository {
  NutritionRepository({
    NutritionApiService? service,
    LocalDatabaseService? database,
  }) : _service = service ?? NutritionApiService(),
       _ownsService = service == null,
       _database = database ?? LocalDatabaseService.instance;

  final NutritionApiService _service;
  final bool _ownsService;
  final LocalDatabaseService _database;

  // Shared by every repository instance, so the Home screen and the meal
  // details screen never calculate the same recipe twice.
  static final Map<String, NutritionModel> _memory = {};
  static final Map<String, Future<NutritionModel>> _inFlight = {};

  /// Wakes the nutrition server up. A sleeping server is the biggest part of
  /// the first calculation, so Home calls this as soon as it opens.
  Future<void> warmUp() async {
    try {
      await _service.warmUp();
    } catch (_) {}
  }

  Future<NutritionModel> calculateMealNutrition(
    List<MealIngredient> ingredients,
  ) async {
    if (ingredients.isEmpty) {
      throw const ApiException(
        message: 'No ingredients available for nutrition calculation.',
      );
    }

    final key = _cacheKey(ingredients);

    final cached = _memory[key];
    if (cached != null) return cached;

    // Same recipe requested twice at once -> one network call.
    final pending = _inFlight[key];
    if (pending != null) return pending;

    final future = _load(key, ingredients);
    _inFlight[key] = future;
    try {
      return await future;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<NutritionModel> _load(
    String key,
    List<MealIngredient> ingredients,
  ) async {
    final stored = await _readStored(key);
    if (stored != null) {
      _memory[key] = stored;
      return stored;
    }

    final payload = ingredients.map((ingredient) => ingredient.toJson()).toList();
    final response = await _service.calculateRecipe(payload);

    if (response['success'] != true) {
      throw ApiException(
        message: (response['message'] ?? 'Nutrition calculation failed.')
            .toString(),
      );
    }

    final model = NutritionModel.fromJson(response);
    _memory[key] = model;
    unawaited(_writeStored(key, response));
    return model;
  }

  Future<NutritionModel?> _readStored(String key) async {
    try {
      final raw = await _database.getCacheValue('nutrition:$key');
      if (raw == null) return null;
      return NutritionModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeStored(String key, Map<String, dynamic> response) async {
    try {
      await _database.putCacheValue('nutrition:$key', jsonEncode(response));
    } catch (_) {}
  }

  /// Same ingredients + measures always give the same key.
  String _cacheKey(List<MealIngredient> ingredients) => ingredients
      .map((i) => '${i.name.trim().toLowerCase()}|${i.measure.trim().toLowerCase()}')
      .join(';');

  void dispose() {
    if (_ownsService) {
      _service.dispose();
    }
  }
}
