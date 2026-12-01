import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nutri_mate/core/network/api_exception.dart';
import 'package:nutri_mate/data/dataresource/local_database_service.dart';
import 'package:nutri_mate/data/dataresource/nutrition_api_service.dart';
import 'package:nutri_mate/data/models/meal_model.dart';
import 'package:nutri_mate/data/repositories/nutrition_repository.dart';

class _MockService extends Mock implements NutritionApiService {}

class _MockDatabase extends Mock implements LocalDatabaseService {}

Map<String, dynamic> _response({num calories = 500}) => {
  'success': true,
  'scope': 'whole_recipe',
  'nutrition': {
    'calories': calories,
    'protein': 20,
    'carbohydrates': 50,
    'fat': 10,
  },
};

// The repository keeps results in a static memory cache, so every test uses
// its own ingredient names.
List<MealIngredient> _ingredients(String tag) => [
  MealIngredient(name: 'rice $tag', measure: '1 cup'),
  MealIngredient(name: 'beans $tag', measure: '2 tbsp'),
];

void main() {
  late _MockService service;
  late _MockDatabase database;
  late NutritionRepository repository;

  setUpAll(() {
    registerFallbackValue(<Map<String, dynamic>>[]);
    registerFallbackValue('');
  });

  setUp(() {
    service = _MockService();
    database = _MockDatabase();
    when(() => database.getCacheValue(any())).thenAnswer((_) async => null);
    when(() => database.putCacheValue(any(), any())).thenAnswer((_) async {});
    repository = NutritionRepository(service: service, database: database);
  });

  test('throws when there are no ingredients', () async {
    await expectLater(
      repository.calculateMealNutrition(const []),
      throwsA(isA<ApiException>()),
    );
    verifyNever(() => service.calculateRecipe(any()));
  });

  test('sends name and measure and parses the result', () async {
    when(() => service.calculateRecipe(any()))
        .thenAnswer((_) async => _response(calories: 640));

    final result = await repository.calculateMealNutrition(_ingredients('a'));

    expect(result.calories, 640);
    final sent = verify(() => service.calculateRecipe(captureAny()))
        .captured
        .single as List<Map<String, dynamic>>;
    expect(sent.first, {'name': 'rice a', 'measure': '1 cup'});
  });

  test('second request for the same recipe does not call the server', () async {
    when(() => service.calculateRecipe(any()))
        .thenAnswer((_) async => _response());

    await repository.calculateMealNutrition(_ingredients('b'));
    await repository.calculateMealNutrition(_ingredients('b'));

    verify(() => service.calculateRecipe(any())).called(1);
  });

  test('two requests at the same time share one server call', () async {
    when(() => service.calculateRecipe(any())).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return _response();
    });

    final results = await Future.wait([
      repository.calculateMealNutrition(_ingredients('c')),
      repository.calculateMealNutrition(_ingredients('c')),
    ]);

    expect(results.first.calories, results.last.calories);
    verify(() => service.calculateRecipe(any())).called(1);
  });

  test('uses the saved result from local storage without the server', () async {
    when(() => database.getCacheValue(any())).thenAnswer(
      (_) async => jsonEncode(_response(calories: 321)),
    );

    final result = await repository.calculateMealNutrition(_ingredients('d'));

    expect(result.calories, 321);
    verifyNever(() => service.calculateRecipe(any()));
  });

  test('saves a new result in local storage', () async {
    when(() => service.calculateRecipe(any()))
        .thenAnswer((_) async => _response());

    await repository.calculateMealNutrition(_ingredients('e'));
    await Future<void>.delayed(Duration.zero);

    verify(() => database.putCacheValue(any(), any())).called(1);
  });

  test('a broken local cache falls back to the server', () async {
    when(() => database.getCacheValue(any())).thenThrow(Exception('db'));
    when(() => service.calculateRecipe(any()))
        .thenAnswer((_) async => _response(calories: 111));

    final result = await repository.calculateMealNutrition(_ingredients('f'));

    expect(result.calories, 111);
  });

  test('success=false from the server becomes an ApiException', () async {
    when(() => service.calculateRecipe(any())).thenAnswer(
      (_) async => {'success': false, 'message': 'No match'},
    );

    await expectLater(
      repository.calculateMealNutrition(_ingredients('g')),
      throwsA(
        isA<ApiException>().having((e) => e.message, 'message', 'No match'),
      ),
    );
  });

  test('a failed calculation is not cached', () async {
    var calls = 0;
    when(() => service.calculateRecipe(any())).thenAnswer((_) async {
      calls++;
      if (calls == 1) throw const ApiException(message: 'down');
      return _response(calories: 222);
    });

    await expectLater(
      repository.calculateMealNutrition(_ingredients('h')),
      throwsA(isA<ApiException>()),
    );
    final result = await repository.calculateMealNutrition(_ingredients('h'));

    expect(result.calories, 222);
  });

  test('warmUp never throws', () async {
    when(() => service.warmUp()).thenThrow(Exception('boom'));

    await repository.warmUp();
  });
}
