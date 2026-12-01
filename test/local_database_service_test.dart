import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/data/dataresource/local_database_service.dart';
import 'package:nutri_mate/data/models/app_notification.dart';
import 'package:nutri_mate/data/models/meal_model.dart';
import 'package:nutri_mate/data/models/planned_meal.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:nutri_mate/data/models/nutrition_model.dart';

MealModel _meal(String id) => MealModel(
  idMeal: id,
  strMeal: 'Meal $id',
  strMealThumb: 'https://example.com/$id.jpg',
  strCategory: 'Beef',
  strArea: 'Algerian',
);

PlannedMeal _planned(String id, DateTime day, String slot) => PlannedMeal(
  idMeal: id,
  strMeal: 'Meal $id',
  strMealThumb: 'https://example.com/$id.jpg',
  day: day,
  slot: slot,
);

void main() {
  late LocalDatabaseService db;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await LocalDatabaseService.instance.resetForTests();
    await deleteDatabase(p.join(await getDatabasesPath(), 'nutrimate_home.db'));
  });

  setUp(() => db = LocalDatabaseService.instance);

  tearDownAll(() => LocalDatabaseService.instance.resetForTests());


  group('logMeal', () {
    test('rejects an empty uid and the guest uid', () {
      expect(
            () => db.logMeal('', _meal('1')),
        throwsA(isA<LocalDatabaseException>()),
      );
      expect(
            () => db.logMeal('guest', _meal('1')),
        throwsA(isA<LocalDatabaseException>()),
      );
    });

    test('saves the meal and bumps mealLogsRevision', () async {
      const uid = 'user-save';
      final before = db.mealLogsRevision.value;
      final at = DateTime(2026, 11, 30, 12, 30);

      await db.logMeal(uid, _meal('52'), eatenAt: at);

      expect(db.mealLogsRevision.value, before + 1);

      final logs = await db.getMealLogs(uid, start: at, end: at);
      expect(logs, hasLength(1));
      expect(logs.first['strMeal'], 'Meal 52');
      expect(logs.first['strMealThumb'], 'https://example.com/52.jpg');
      expect(logs.first['strCategory'], 'Beef');
      expect(logs.first['loggedAt'], at.millisecondsSinceEpoch);
      expect(logs.first['calories'], isNull);
    });

    test('consumes only the planned meal matching uid, date, and slot', () async {
      const uid = 'user-consume-match';
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day);
      final at = DateTime(day.year, day.month, day.day, 12, 30);
      final matchingMeal = _planned('planned-match', day, 'Lunch');
      await db.savePlannedMeal(uid, matchingMeal);
      await db.savePlannedMeal(
        'another-user',
        _planned('planned-match', day, 'Lunch'),
      );
      await db.savePlannedMeal(
        uid,
        _planned('planned-match', day, 'Breakfast'),
      );

      await db.logMeal(uid, _meal('planned-match'), eatenAt: at);

      final consumed = await db.getPlannedMeal(uid, day, 'Lunch');
      expect(consumed!.isConsumed, isTrue);
      expect(consumed.consumedAt, at);
      expect(
        (await db.getPlannedMeal('another-user', day, 'Lunch'))!.isConsumed,
        isFalse,
      );
      expect(
        (await db.getPlannedMeal(uid, day, 'Breakfast'))!.isConsumed,
        isFalse,
      );
    });

    test('consumes a unique planned meal outside a standard meal window', () async {
      const uid = 'user-consume-snack';
      final now = DateTime.now();
      final day = DateTime(now.year, now.month, now.day);
      await db.savePlannedMeal(
        uid,
        _planned('planned-snack', day, 'Lunch'),
      );

      await db.logMeal(
        uid,
        _meal('planned-snack'),
        eatenAt: DateTime(day.year, day.month, day.day, 16),
      );

      final planned = await db.getPlannedMeal(uid, day, 'Lunch');
      expect(planned!.isConsumed, isTrue);
      expect(planned.consumedAt, DateTime(day.year, day.month, day.day, 16));
    });

    test('does not bump mealLogsRevision when it fails', () async {
      final before = db.mealLogsRevision.value;

      await expectLater(
        db.logMeal('guest', _meal('1')),
        throwsA(isA<LocalDatabaseException>()),
      );

      expect(db.mealLogsRevision.value, before);
    });
  });

  group('getMealLogs', () {
    test('returns nothing for the guest uid', () async {
      final logs = await db.getMealLogs(
        'guest',
        start: DateTime(2020),
        end: DateTime(2030),
      );
      expect(logs, isEmpty);
    });

    test('only returns the logs of the requested user', () async {
      final at = DateTime(2026, 11, 30, 9);
      await db.logMeal('user-a', _meal('1'), eatenAt: at);
      await db.logMeal('user-b', _meal('2'), eatenAt: at);

      final logs = await db.getMealLogs('user-a', start: at, end: at);

      expect(logs, hasLength(1));
      expect(logs.first['idMeal'], '1');
    });

    test('filters by date range and includes the whole last day', () async {
      const uid = 'user-range';
      await db.logMeal(uid, _meal('1'), eatenAt: DateTime(2026, 11, 1, 8));
      await db.logMeal(uid, _meal('2'), eatenAt: DateTime(2026, 11, 2, 23, 30));
      await db.logMeal(uid, _meal('3'), eatenAt: DateTime(2026, 11, 5, 12));

      final logs = await db.getMealLogs(
        uid,
        start: DateTime(2026, 11, 1),
        end: DateTime(2026, 11, 2),
      );

      expect(logs.map((r) => r['idMeal']), ['1', '2']);
    });

    test('returns logs oldest first', () async {
      const uid = 'user-order';
      await db.logMeal(uid, _meal('late'), eatenAt: DateTime(2026, 11, 3, 20));
      await db.logMeal(uid, _meal('early'), eatenAt: DateTime(2026, 11, 3, 7));

      final logs = await db.getMealLogs(
        uid,
        start: DateTime(2026, 11, 3),
        end: DateTime(2026, 11, 3),
      );

      expect(logs.map((r) => r['idMeal']), ['early', 'late']);
    });

    test('keeps two logs of the same meal at different times', () async {
      const uid = 'user-twice';
      await db.logMeal(uid, _meal('9'), eatenAt: DateTime(2026, 11, 4, 8));
      await db.logMeal(uid, _meal('9'), eatenAt: DateTime(2026, 11, 4, 19));

      final logs = await db.getMealLogs(
        uid,
        start: DateTime(2026, 11, 4),
        end: DateTime(2026, 11, 4),
      );

      expect(logs, hasLength(2));
    });
  });


  group('favorites', () {
    test('setFavorite adds a meal for that user only', () async {
      await db.setFavorite('fav-a', _meal('10'), true);

      expect(await db.isFavorite('fav-a', '10'), isTrue);
      expect(await db.isFavorite('fav-b', '10'), isFalse);

      final favorites = await db.getFavorites('fav-a');
      expect(favorites.map((m) => m.idMeal), ['10']);
      expect(await db.getFavorites('fav-b'), isEmpty);
    });

    test('setFavorite false removes it', () async {
      await db.setFavorite('fav-c', _meal('11'), true);
      await db.setFavorite('fav-c', _meal('11'), false);

      expect(await db.isFavorite('fav-c', '11'), isFalse);
      expect(await db.getFavorites('fav-c'), isEmpty);
    });

    test('getFavorites returns the newest favorite first', () async {
      await db.setFavorite('fav-d', _meal('20'), true);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.setFavorite('fav-d', _meal('21'), true);

      final favorites = await db.getFavorites('fav-d');

      expect(favorites.map((m) => m.idMeal), ['21', '20']);
    });
  });


  group('planned meals', () {
    DateTime futureDay(int days) {
      final now = DateTime.now();
      return DateTime(now.year, now.month, now.day).add(Duration(days: days));
    }

    test('saves and reads a planned meal', () async {
      final day = futureDay(1);
      await db.savePlannedMeal('plan-a', _planned('1', day, 'Lunch'));

      final meal = await db.getPlannedMeal('plan-a', day, 'Lunch');

      expect(meal, isNotNull);
      expect(meal!.strMeal, 'Meal 1');
      expect(await db.getPlannedMeal('plan-b', day, 'Lunch'), isNull);
    });

    test('saving the same slot again replaces the meal', () async {
      final day = futureDay(2);
      await db.savePlannedMeal('plan-c', _planned('1', day, 'Dinner'));
      await db.savePlannedMeal('plan-c', _planned('2', day, 'Dinner'));

      final meal = await db.getPlannedMeal('plan-c', day, 'Dinner');

      expect(meal!.idMeal, '2');
      final all = await db.getPlannedMealsBetween('plan-c', day, day);
      expect(all, hasLength(1));
    });

    test('rejects saving and removing on a past day', () async {
      final past = futureDay(-1);

      await expectLater(
        db.savePlannedMeal('plan-d', _planned('1', past, 'Lunch')),
        throwsA(isA<LocalDatabaseException>()),
      );
      await expectLater(
        db.removePlannedMeal('plan-d', _planned('1', past, 'Lunch')),
        throwsA(isA<LocalDatabaseException>()),
      );
    });

    test('removePlannedMeal deletes the slot', () async {
      final day = futureDay(3);
      final meal = _planned('1', day, 'Breakfast');
      await db.savePlannedMeal('plan-e', meal);

      await db.removePlannedMeal('plan-e', meal);

      expect(await db.getPlannedMeal('plan-e', day, 'Breakfast'), isNull);
    });

    test('orders meals of a day Breakfast, Lunch, Dinner', () async {
      final day = futureDay(4);
      await db.savePlannedMeal('plan-f', _planned('3', day, 'Dinner'));
      await db.savePlannedMeal('plan-f', _planned('1', day, 'Breakfast'));
      await db.savePlannedMeal('plan-f', _planned('2', day, 'Lunch'));

      final meals = await db.getPlannedMealsBetween('plan-f', day, day);

      expect(meals.map((m) => m.slot), ['Breakfast', 'Lunch', 'Dinner']);
    });

    test('getUpcomingPlannedMeals returns only future meals', () async {
      final day = futureDay(5);
      await db.savePlannedMeal('plan-g', _planned('1', day, 'Lunch'));

      final upcoming = await db.getUpcomingPlannedMeals('plan-g');

      expect(upcoming.map((m) => m.idMeal), ['1']);
      expect(await db.getUpcomingPlannedMeals('plan-h'), isEmpty);
    });
  });
  test('stores the nutrition values used by Insights', () async {
    const uid = 'user-nutrition';
    final at = DateTime(2026, 11, 30, 13);

    await db.logMeal(
      uid,
      _meal('77'),
      nutrition: const NutritionModel(
        calories: 898,
        protein: 52.5,
        carbohydrates: 40,
        fat: 61,
        fiber: 5,
        scope: 'per_serving',
        isComplete: true,
        isEstimated: true,
        missingNutrients: [],
        unresolvedIngredients: [],
      ),
      eatenAt: at,
    );

    final row = (await db.getMealLogs(uid, start: at, end: at)).single;

    expect(row['calories'], 898);
    expect(row['protein'], 52.5);
    expect(row['carbohydrates'], 40);
    expect(row['fat'], 61);
    expect(row['isEstimated'], 1);
  });


  group('app cache', () {
    test('returns null for a key that was never saved', () async {
      expect(await db.getCacheValue('missing-key'), isNull);
    });

    test('saves and reads a value', () async {
      await db.putCacheValue('nutrition:test', '{"calories":100}');

      expect(await db.getCacheValue('nutrition:test'), '{"calories":100}');
    });

    test('saving the same key again replaces the old value', () async {
      await db.putCacheValue('mealOfDay:2026-12-01', 'first');
      await db.putCacheValue('mealOfDay:2026-12-01', 'second');

      expect(await db.getCacheValue('mealOfDay:2026-12-01'), 'second');
    });

    test('different keys do not affect each other', () async {
      await db.putCacheValue('a', '1');
      await db.putCacheValue('b', '2');

      expect(await db.getCacheValue('a'), '1');
      expect(await db.getCacheValue('b'), '2');
    });
  });

  test('upgrades planned meals with consumption columns without data loss', () async {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    final rawDb = await db.database;
    await rawDb.execute('DROP TABLE planned_meals');
    await rawDb.execute('''
      CREATE TABLE planned_meals (
        localId INTEGER PRIMARY KEY AUTOINCREMENT,
        idMeal TEXT NOT NULL,
        strMeal TEXT NOT NULL,
        strMealThumb TEXT NOT NULL,
        strCategory TEXT,
        strArea TEXT,
        day TEXT NOT NULL,
        slot TEXT NOT NULL,
        slotOrder INTEGER NOT NULL,
        servings INTEGER NOT NULL DEFAULT 1,
        calories INTEGER NOT NULL DEFAULT 0,
        uid TEXT NOT NULL,
        UNIQUE(uid, day, slot)
      )
    ''');
    await rawDb.insert('planned_meals', {
      'idMeal': 'legacy',
      'strMeal': 'Legacy meal',
      'strMealThumb': '',
      'day': day.toIso8601String(),
      'slot': 'Lunch',
      'slotOrder': 1,
      'servings': 1,
      'calories': 0,
      'uid': 'upgrade-user',
    });
    await rawDb.execute('PRAGMA user_version = 7');
    await db.resetForTests();

    final migrated = await db.getPlannedMealsBetween(
      'upgrade-user',
      day,
      day,
    );

    expect(migrated, hasLength(1));
    expect(migrated.single.idMeal, 'legacy');
    expect(migrated.single.isConsumed, isFalse);
    expect(migrated.single.consumedAt, isNull);
  });

  test('persists meal reminder metadata on in-app notifications', () async {
    final dayKey = DateTime(2026, 12, 1).toIso8601String();
    await db.addAppNotification(
      AppNotification(
        uid: 'notification-user',
        title: 'Lunch meal reminder',
        body: 'Soup is scheduled for lunch',
        triggeredAt: DateTime(2026, 12, 1, 13),
        idMeal: '52772',
        slot: 'Lunch',
        dayKey: dayKey,
      ),
    );

    final notification = (await db.getAppNotifications(
      'notification-user',
    )).single;

    expect(notification.idMeal, '52772');
    expect(notification.slot, 'Lunch');
    expect(notification.dayKey, dayKey);
    expect(notification.copyWith(isRead: true).idMeal, '52772');

    await db.markAppNotificationRead('notification-user', notification.id!);

    expect(
      (await db.getAppNotifications('notification-user')).single.isRead,
      isTrue,
    );
  });

  test('loads a cached meal by its identifier', () async {
    await db.cacheMeals([_meal('cached-meal')]);

    final meal = await db.getCachedMealById('cached-meal');

    expect(meal?.idMeal, 'cached-meal');
    expect(await db.getCachedMealById('missing-meal'), isNull);
  });

  test(
    'adds reminder metadata columns without losing old notifications',
    () async {
      final rawDb = await db.database;
      await rawDb.execute('DROP TABLE app_notifications');
      await rawDb.execute('''
      CREATE TABLE app_notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        uid TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        triggeredAt INTEGER NOT NULL,
        isRead INTEGER NOT NULL DEFAULT 0
      )
    ''');
      await rawDb.insert('app_notifications', {
        'uid': 'legacy-notification-user',
        'title': 'Lunch meal reminder',
        'body': 'Legacy meal reminder',
        'triggeredAt': DateTime(2026, 12, 1, 13).millisecondsSinceEpoch,
        'isRead': 1,
      });
      await rawDb.execute('PRAGMA user_version = 8');
      await db.resetForTests();

      final notifications = await db.getAppNotifications(
        'legacy-notification-user',
      );

      expect(notifications, hasLength(1));
      expect(notifications.single.isRead, isTrue);
      expect(notifications.single.idMeal, isNull);
      expect(notifications.single.slot, isNull);
      expect(notifications.single.dayKey, isNull);
    },
  );
}
