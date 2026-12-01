import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/data/models/meal_model.dart';

Map<String, dynamic> _json({String? instructions = 'Mix and bake.'}) => {
  'idMeal': '52772',
  'strMeal': 'Teriyaki Chicken',
  'strCategory': 'Chicken',
  'strArea': 'Japanese',
  'strMealThumb': 'https://example.com/chicken.jpg',
  'strInstructions': instructions,
  'strYoutube': 'https://www.youtube.com/watch?v=4aZr5hZXP_s',
  'strIngredient1': ' soy sauce ',
  'strMeasure1': ' 3/4 cup ',
  'strIngredient2': 'chicken',
  'strMeasure2': '2 lb',
  'strIngredient3': '',
  'strMeasure3': ' ',
  'strIngredient4': null,
};

void main() {
  group('MealModel.fromJson', () {
    test('reads basic fields and trims ingredients', () {
      final meal = MealModel.fromJson(_json());

      expect(meal.idMeal, '52772');
      expect(meal.strMeal, 'Teriyaki Chicken');
      expect(meal.strCategory, 'Chicken');
      expect(meal.strArea, 'Japanese');
      expect(meal.ingredients, hasLength(2));
      expect(meal.ingredients.first.name, 'soy sauce');
      expect(meal.ingredients.first.measure, '3/4 cup');
    });

    test('skips empty and null ingredient slots', () {
      final meal = MealModel.fromJson(_json());

      expect(meal.ingredients.map((i) => i.name), ['soy sauce', 'chicken']);
    });

    test('detailsLoaded is true only when instructions have text', () {
      expect(MealModel.fromJson(_json()).detailsLoaded, isTrue);
      expect(MealModel.fromJson(_json(instructions: '   ')).detailsLoaded,
          isFalse);
      expect(MealModel.fromJson(_json(instructions: null)).detailsLoaded,
          isFalse);
    });

    test('blank optional text becomes null', () {
      final meal = MealModel.fromJson({
        ..._json(),
        'strCategory': '  ',
        'strYoutube': '',
      });

      expect(meal.strCategory, isNull);
      expect(meal.strYoutube, isNull);
    });
  });

  group('MealModel.fromFilterJson', () {
    test('uses the category / area given by the filter', () {
      final meal = MealModel.fromFilterJson(
        {'idMeal': '1', 'strMeal': 'Soup', 'strMealThumb': 't.jpg'},
        category: 'Starter',
        area: 'French',
      );

      expect(meal.strCategory, 'Starter');
      expect(meal.strArea, 'French');
      expect(meal.detailsLoaded, isFalse);
      expect(meal.ingredients, isEmpty);
    });
  });

  group('MealModel.mergeDetails', () {
    test('keeps the thumbnail when details have none and adds ingredients', () {
      const partial = MealModel(
        idMeal: '1',
        strMeal: 'Soup',
        strMealThumb: 'thumb.jpg',
        strCategory: 'Starter',
      );
      final details = MealModel.fromJson({
        'idMeal': '1',
        'strMeal': 'Soup',
        'strMealThumb': '',
        'strInstructions': 'Boil.',
        'strIngredient1': 'water',
        'strMeasure1': '1 l',
      });

      final merged = partial.mergeDetails(details);

      expect(merged.strMealThumb, 'thumb.jpg');
      expect(merged.strCategory, 'Starter');
      expect(merged.strInstructions, 'Boil.');
      expect(merged.ingredients, hasLength(1));
      expect(merged.detailsLoaded, isTrue);
    });

    test('keeps old ingredients when details have none', () {
      final base = MealModel.fromJson(_json());
      const details = MealModel(idMeal: '52772', strMeal: '', strMealThumb: '');

      expect(base.mergeDetails(details).ingredients, hasLength(2));
    });
  });

  group('database and cache maps', () {
    test('toDbMap / fromDbMap round trip (ingredients are not stored)', () {
      final meal = MealModel.fromJson(_json());

      final restored = MealModel.fromDbMap(meal.toDbMap());

      expect(restored.idMeal, meal.idMeal);
      expect(restored.strInstructions, meal.strInstructions);
      expect(restored.detailsLoaded, isTrue);
      expect(restored.ingredients, isEmpty);
    });

    test('toCacheMap / fromCacheMap keeps the ingredients', () {
      final meal = MealModel.fromJson(_json());

      final restored = MealModel.fromCacheMap(meal.toCacheMap());

      expect(restored.idMeal, meal.idMeal);
      expect(restored.strYoutube, meal.strYoutube);
      expect(restored.ingredients.map((i) => i.name), ['soy sauce', 'chicken']);
      expect(restored.ingredients.first.measure, '3/4 cup');
    });
  });
}
