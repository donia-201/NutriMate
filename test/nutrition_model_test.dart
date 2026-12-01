import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/data/models/nutrition_model.dart';
import 'package:nutri_mate/data/models/nutrition_summary.dart';

void main() {
  group('NutritionModel.fromJson', () {
    test('reads numbers, flags and lists', () {
      final model = NutritionModel.fromJson({
        'success': true,
        'scope': 'per_serving',
        'isComplete': true,
        'isEstimated': true,
        'disclaimer': 'Estimate only',
        'missingNutrients': ['fiber'],
        'unresolvedIngredients': [
          {'name': 'saffron'},
        ],
        'nutrition': {
          'calories': 450,
          'protein': '30.5',
          'carbohydrates': 40,
          'fat': 12.25,
          'fiber': null,
        },
      });

      expect(model.calories, 450);
      expect(model.protein, 30.5);
      expect(model.carbohydrates, 40);
      expect(model.fat, 12.25);
      expect(model.fiber, isNull);
      expect(model.scope, 'per_serving');
      expect(model.isComplete, isTrue);
      expect(model.isEstimated, isTrue);
      expect(model.missingNutrients, ['fiber']);
      expect(model.unresolvedIngredients.single['name'], 'saffron');
      expect(model.disclaimer, 'Estimate only');
    });

    test('missing nutrition block gives null values and safe defaults', () {
      final model = NutritionModel.fromJson({'success': true});

      expect(model.calories, isNull);
      expect(model.protein, isNull);
      expect(model.scope, 'whole_recipe');
      expect(model.isComplete, isFalse);
      expect(model.missingNutrients, isEmpty);
    });

    test('text that is not a number becomes null', () {
      final model = NutritionModel.fromJson({
        'nutrition': {'calories': 'n/a'},
      });

      expect(model.calories, isNull);
    });
  });

  group('NutritionSummary', () {
    test('accepts "carbs" as a name for carbohydrates', () {
      final summary = NutritionSummary.fromJson({
        'calories': 300,
        'carbs': '25',
      });

      expect(summary.calories, 300);
      expect(summary.carbohydrates, 25);
    });

    test('toJson / fromJson round trip', () {
      const summary = NutritionSummary(
        calories: 100,
        protein: 5,
        carbohydrates: 10,
        fat: 2,
        isComplete: true,
        scope: 'whole_recipe',
        missingNutrients: ['fiber'],
      );

      final restored = NutritionSummary.fromJson(summary.toJson());

      expect(restored.calories, 100);
      expect(restored.isComplete, isTrue);
      expect(restored.scope, 'whole_recipe');
      expect(restored.missingNutrients, ['fiber']);
    });
  });
}
