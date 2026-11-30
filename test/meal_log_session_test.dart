import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nutri_mate/data/dataresource/local_database_service.dart';
import 'package:nutri_mate/data/models/meal_model.dart';
import 'package:nutri_mate/data/models/nutrition_model.dart';
import 'package:nutri_mate/presentation/cubit/meal_log_session.dart';

class _MockDatabase extends Mock implements LocalDatabaseService {}

MealModel _meal(String id) =>
    MealModel(idMeal: id, strMeal: 'Meal $id', strMealThumb: '');

const _nutrition = NutritionModel(
  calories: 500,
  protein: 30,
  carbohydrates: 50,
  fat: 20,
  fiber: 4,
  scope: 'per_serving',
  isComplete: true,
  isEstimated: false,
  missingNutrients: [],
  unresolvedIngredients: [],
);

void main() {
  late _MockDatabase database;
  late MealLogSession session;
  late int notifications;

  setUpAll(() => registerFallbackValue(_meal('fallback')));

  setUp(() {
    database = _MockDatabase();
    session = MealLogSession(database: database);
    notifications = 0;
    session.addListener(() => notifications++);
  });

  tearDown(() => session.dispose());

  // ---------------------------------------------------------------------------
  // stageMeal
  // ---------------------------------------------------------------------------

  group('stageMeal', () {
    test('adds an entry and notifies listeners', () {
      final at = DateTime(2026, 11, 30, 12);
      session.stageMeal(_meal('1'), nutrition: _nutrition, eatenAt: at);

      expect(session.entries, hasLength(1));
      expect(session.entries.first.meal.idMeal, '1');
      expect(session.entries.first.nutrition, _nutrition);
      expect(session.hasEntries, isTrue);
      expect(session.selectedDateTime, at);
      expect(notifications, 1);
    });

    test('same meal at the same time is added only once', () {
      final at = DateTime(2026, 11, 30, 12);
      session.stageMeal(_meal('1'), eatenAt: at);
      session.stageMeal(_meal('1'), eatenAt: at);

      expect(session.entries, hasLength(1));
      expect(notifications, 1);
    });

    test('same meal at different times is kept twice', () {
      session.stageMeal(_meal('1'), eatenAt: DateTime(2026, 11, 30, 12));
      session.stageMeal(_meal('1'), eatenAt: DateTime(2026, 11, 30, 18));

      expect(session.entries, hasLength(2));
    });

    test('different meals at the same time are both kept', () {
      final at = DateTime(2026, 11, 30, 12);
      session.stageMeal(_meal('1'), eatenAt: at);
      session.stageMeal(_meal('2'), eatenAt: at);

      expect(session.entries, hasLength(2));
    });

    test('entries list cannot be modified from outside', () {
      session.stageMeal(_meal('1'));

      expect(() => session.entries.clear(), throwsUnsupportedError);
    });
  });

  // ---------------------------------------------------------------------------
  // removeEntryAt / clear
  // ---------------------------------------------------------------------------

  group('removeEntryAt / clear', () {
    test('removes the entry and ignores a bad index', () {
      final at = DateTime(2026, 11, 30, 12);
      session.stageMeal(_meal('1'), eatenAt: at);
      session.stageMeal(_meal('2'), eatenAt: at);

      session.removeEntryAt(5);
      session.removeEntryAt(-1);
      expect(session.entries, hasLength(2));

      session.removeEntryAt(0);
      expect(session.entries.single.meal.idMeal, '2');
    });

    test('clear empties the session', () {
      session.stageMeal(_meal('1'));
      session.clear();

      expect(session.hasEntries, isFalse);
    });
  });

  // ---------------------------------------------------------------------------
  // updateSelectedDateTime
  // ---------------------------------------------------------------------------

  test('updateSelectedDateTime changes every staged entry', () {
    session.stageMeal(_meal('1'), eatenAt: DateTime(2026, 11, 30, 12));
    session.stageMeal(_meal('2'), eatenAt: DateTime(2026, 11, 30, 13));

    final newTime = DateTime(2026, 11, 29, 8, 30);
    session.updateSelectedDateTime(newTime);

    expect(session.selectedDateTime, newTime);
    expect(session.entries.every((e) => e.eatenAt == newTime), isTrue);
  });

  // ---------------------------------------------------------------------------
  // confirmAll
  // ---------------------------------------------------------------------------

  group('confirmAll', () {
    test('logs every entry under the uid, then clears the session', () async {
      when(
            () => database.logMeal(
          any(),
          any(),
          nutrition: any(named: 'nutrition'),
          eatenAt: any(named: 'eatenAt'),
        ),
      ).thenAnswer((_) async {});
      final at = DateTime(2026, 11, 30, 12);
      session.stageMeal(_meal('1'), nutrition: _nutrition, eatenAt: at);
      session.stageMeal(_meal('2'), eatenAt: at);

      await session.confirmAll('user-1');

      verify(
            () => database.logMeal(
          'user-1',
          any(that: isA<MealModel>().having((m) => m.idMeal, 'id', '1')),
          nutrition: _nutrition,
          eatenAt: at,
        ),
      ).called(1);
      verify(
            () => database.logMeal(
          'user-1',
          any(that: isA<MealModel>().having((m) => m.idMeal, 'id', '2')),
          nutrition: null,
          eatenAt: at,
        ),
      ).called(1);
      expect(session.hasEntries, isFalse);
    });

    test('keeps the entry when saving fails', () async {
      when(
            () => database.logMeal(
          any(),
          any(),
          nutrition: any(named: 'nutrition'),
          eatenAt: any(named: 'eatenAt'),
        ),
      ).thenThrow(
        const LocalDatabaseException(
          type: LocalDatabaseErrorType.write,
          message: 'Could not log this meal.',
        ),
      );
      session.stageMeal(_meal('1'));

      await expectLater(
        session.confirmAll('user-1'),
        throwsA(isA<LocalDatabaseException>()),
      );

      expect(session.entries, hasLength(1));
    });

    test('keeps only the entries that were not saved yet', () async {
      var calls = 0;
      when(
            () => database.logMeal(
          any(),
          any(),
          nutrition: any(named: 'nutrition'),
          eatenAt: any(named: 'eatenAt'),
        ),
      ).thenAnswer((_) async {
        calls++;
        if (calls == 2) {
          throw const LocalDatabaseException(
            type: LocalDatabaseErrorType.write,
            message: 'Could not log this meal.',
          );
        }
      });
      final at = DateTime(2026, 11, 30, 12);
      session.stageMeal(_meal('1'), eatenAt: at);
      session.stageMeal(_meal('2'), eatenAt: at);

      await expectLater(
        session.confirmAll('user-1'),
        throwsA(isA<LocalDatabaseException>()),
      );

      // الأولى اتسجلت واتشالت، والتانية لسه مستنية
      expect(session.entries.map((e) => e.meal.idMeal), ['2']);
    });

    test('notifies listeners even when saving fails', () async {
      when(
            () => database.logMeal(
          any(),
          any(),
          nutrition: any(named: 'nutrition'),
          eatenAt: any(named: 'eatenAt'),
        ),
      ).thenThrow(
        const LocalDatabaseException(
          type: LocalDatabaseErrorType.write,
          message: 'Could not log this meal.',
        ),
      );
      session.stageMeal(_meal('1'));
      final before = notifications;

      await expectLater(
        session.confirmAll('user-1'),
        throwsA(isA<LocalDatabaseException>()),
      );

      expect(notifications, before + 1);
    });
  });
}