import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/data/models/app_notification.dart';
import 'package:nutri_mate/data/models/meal_model.dart';
import 'package:nutri_mate/data/models/planned_meal.dart';

void main() {
  group('PlannedMeal', () {
    const meal = MealModel(
      idMeal: '9',
      strMeal: 'Pasta',
      strMealThumb: 'pasta.jpg',
      strCategory: 'Pasta',
      strArea: 'Italian',
    );

    test('fromMeal removes the time of day', () {
      final planned = PlannedMeal.fromMeal(
        meal: meal,
        day: DateTime(2026, 12, 5, 18, 45),
        slot: 'Dinner',
        calories: 620,
      );

      expect(planned.day, DateTime(2026, 12, 5));
      expect(planned.slot, 'Dinner');
      expect(planned.calories, 620);
      expect(planned.servings, 1);
      expect(planned.strArea, 'Italian');
    });

    test('dayKey is the same for any time on the same day', () {
      final morning = PlannedMeal.fromMeal(
        meal: meal,
        day: DateTime(2026, 12, 5, 7),
        slot: 'Breakfast',
      );
      final night = PlannedMeal.fromMeal(
        meal: meal,
        day: DateTime(2026, 12, 5, 23),
        slot: 'Dinner',
      );

      expect(morning.dayKey, night.dayKey);
    });

    test('toDbMap / fromDbMap round trip', () {
      final planned = PlannedMeal.fromMeal(
        meal: meal,
        day: DateTime(2026, 12, 5),
        slot: 'Lunch',
        servings: 2,
        calories: 800,
      );

      final restored = PlannedMeal.fromDbMap({...planned.toDbMap(), 'localId': 4});

      expect(restored.localId, 4);
      expect(restored.idMeal, '9');
      expect(restored.day, DateTime(2026, 12, 5));
      expect(restored.slot, 'Lunch');
      expect(restored.servings, 2);
      expect(restored.calories, 800);
    });
  });

  group('AppNotification', () {
    final at = DateTime.fromMillisecondsSinceEpoch(1700000000000);

    test('toDbMap / fromDbMap round trip', () {
      final notification = AppNotification(
        id: 3,
        uid: 'u1',
        title: 'Lunch',
        body: 'Pasta at 1 pm',
        triggeredAt: at,
      );

      final restored = AppNotification.fromDbMap({
        ...notification.toDbMap(),
        'id': 3,
      });

      expect(restored.id, 3);
      expect(restored.uid, 'u1');
      expect(restored.triggeredAt, at);
      expect(restored.isRead, isFalse);
    });

    test('copyWith only changes isRead', () {
      final notification = AppNotification(
        uid: 'u1',
        title: 'T',
        body: 'B',
        triggeredAt: at,
      );

      final read = notification.copyWith(isRead: true);

      expect(read.isRead, isTrue);
      expect(read.title, 'T');
      expect(read.triggeredAt, at);
    });
  });
}
