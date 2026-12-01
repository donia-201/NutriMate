import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nutri_mate/data/dataresource/local_database_service.dart';
import 'package:nutri_mate/data/dataresource/meal_api_services.dart';
import 'package:nutri_mate/data/models/meal_model.dart';
import 'package:nutri_mate/data/models/nutrition_model.dart';
import 'package:nutri_mate/data/repositories/nutrition_repository.dart';
import 'package:nutri_mate/presentation/cubit/favorites_cubit.dart';
import 'package:nutri_mate/presentation/cubit/home_cubit.dart';

class _MockApi extends Mock implements MealApiService {}

class _MockDatabase extends Mock implements LocalDatabaseService {}

class _MockConnectivity extends Mock implements Connectivity {}

class _MockAuth extends Mock implements FirebaseAuth {}

class _MockNutrition extends Mock implements NutritionRepository {}

const _randomMeal = MealModel(
  idMeal: '100',
  strMeal: 'Random Meal',
  strMealThumb: 'r.jpg',
  strInstructions: 'Cook.',
  detailsLoaded: true,
  ingredients: [MealIngredient(name: 'egg', measure: '2')],
);

const _savedMeal = MealModel(
  idMeal: '200',
  strMeal: 'Saved Meal',
  strMealThumb: 's.jpg',
  strInstructions: 'Cook.',
  detailsLoaded: true,
  ingredients: [MealIngredient(name: 'rice', measure: '1 cup')],
);

const _nutrition = NutritionModel(
  calories: 500,
  protein: 20,
  carbohydrates: 60,
  fat: 10,
  fiber: 4,
  scope: 'whole_recipe',
  isComplete: true,
  isEstimated: true,
  missingNutrients: [],
  unresolvedIngredients: [],
);

void main() {
  late _MockApi api;
  late _MockDatabase database;
  late _MockConnectivity connectivity;
  late _MockAuth auth;
  late _MockNutrition nutritionRepository;
  late FavoritesCubit favorites;
  late HomeCubit cubit;

  setUpAll(() {
    registerFallbackValue(<MealModel>[]);
    registerFallbackValue('');
    registerFallbackValue(const <MealIngredient>[]);
  });

  setUp(() {
    api = _MockApi();
    database = _MockDatabase();
    connectivity = _MockConnectivity();
    auth = _MockAuth();
    nutritionRepository = _MockNutrition();

    when(() => auth.currentUser).thenReturn(null);
    when(() => auth.authStateChanges())
        .thenAnswer((_) => const Stream<User?>.empty());
    favorites = FavoritesCubit(databaseService: database, auth: auth);

    when(() => database.getCachedMeals(limit: any(named: 'limit')))
        .thenAnswer((_) async => const []);
    when(() => database.cacheMeals(any())).thenAnswer((_) async {});
    when(() => database.putCacheValue(any(), any())).thenAnswer((_) async {});
    when(() => connectivity.checkConnectivity())
        .thenAnswer((_) async => const [ConnectivityResult.wifi]);
    when(() => connectivity.onConnectivityChanged)
        .thenAnswer((_) => const Stream<List<ConnectivityResult>>.empty());
    when(() => api.getCategories()).thenAnswer((_) async => ['Beef', 'Dessert']);
    when(() => api.getPopularMeals()).thenAnswer((_) async => const []);
    when(() => nutritionRepository.warmUp()).thenAnswer((_) async {});
    when(() => nutritionRepository.calculateMealNutrition(any()))
        .thenAnswer((_) async => _nutrition);

    cubit = HomeCubit(
      apiService: api,
      databaseService: database,
      nutritionRepository: nutritionRepository,
      connectivity: connectivity,
      favoritesCubit: favorites,
    );
  });

  tearDown(() async {
    await cubit.close();
    await favorites.close();
  });

  test('asks the API for a random meal the first time today', () async {
    when(() => database.getCacheValue(any())).thenAnswer((_) async => null);
    when(() => api.getRandomMeal()).thenAnswer((_) async => _randomMeal);

    await cubit.initialize();
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.mealOfDay?.idMeal, '100');
    verify(() => api.getRandomMeal()).called(1);
    verify(() => database.putCacheValue(any(), any())).called(1);
  });

  test('keeps the same meal for the whole day (no new random meal)', () async {
    when(() => database.getCacheValue(any())).thenAnswer(
      (_) async => jsonEncode(_savedMeal.toCacheMap()),
    );

    await cubit.initialize();
    await Future<void>.delayed(Duration.zero);

    expect(cubit.state.mealOfDay?.idMeal, '200');
    expect(cubit.state.mealOfDay?.ingredients, hasLength(1));
    verifyNever(() => api.getRandomMeal());
  });

  test('loads categories together with the meal', () async {
    when(() => database.getCacheValue(any())).thenAnswer((_) async => null);
    when(() => api.getRandomMeal()).thenAnswer((_) async => _randomMeal);

    await cubit.initialize();

    expect(cubit.state.categories, ['Beef', 'Dessert']);
    expect(cubit.state.isLoading, isFalse);
  });

  test('calculates nutrition for the meal of the day', () async {
    when(() => database.getCacheValue(any())).thenAnswer((_) async => null);
    when(() => api.getRandomMeal()).thenAnswer((_) async => _randomMeal);

    await cubit.initialize();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(cubit.state.mealNutrition?.calories, 500);
    expect(cubit.state.isNutritionLoading, isFalse);
    expect(cubit.state.nutritionError, isNull);
  });

  test('wakes the nutrition server when Home opens', () async {
    when(() => database.getCacheValue(any())).thenAnswer((_) async => null);
    when(() => api.getRandomMeal()).thenAnswer((_) async => _randomMeal);

    await cubit.initialize();

    verify(() => nutritionRepository.warmUp()).called(1);
  });

  test('a broken local cache still loads a random meal', () async {
    when(() => database.getCacheValue(any())).thenThrow(Exception('db'));
    when(() => api.getRandomMeal()).thenAnswer((_) async => _randomMeal);

    await cubit.initialize();

    expect(cubit.state.mealOfDay?.idMeal, '100');
  });

  test('nutrition failure shows an error but keeps the meal', () async {
    when(() => database.getCacheValue(any())).thenAnswer((_) async => null);
    when(() => api.getRandomMeal()).thenAnswer((_) async => _randomMeal);
    when(() => nutritionRepository.calculateMealNutrition(any()))
        .thenThrow(Exception('server down'));

    await cubit.initialize();
    await Future<void>.delayed(const Duration(milliseconds: 10));

    expect(cubit.state.mealOfDay?.idMeal, '100');
    expect(cubit.state.mealNutrition, isNull);
    expect(cubit.state.nutritionError, isNotNull);
  });
}
