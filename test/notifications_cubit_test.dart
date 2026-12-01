import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nutri_mate/data/dataresource/local_database_service.dart';
import 'package:nutri_mate/data/dataresource/meal_api_services.dart';
import 'package:nutri_mate/data/models/app_notification.dart';
import 'package:nutri_mate/data/models/planned_meal.dart';
import 'package:nutri_mate/presentation/cubit/notifications_cubit.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockLocalDatabaseService extends Mock implements LocalDatabaseService {}

class _MockMealApiService extends Mock implements MealApiService {}

void main() {
  test(
    'marks a notification read in state before persistence completes',
    () async {
      final auth = _MockFirebaseAuth();
      final database = _MockLocalDatabaseService();
      final mealApi = _MockMealApiService();
      final revision = ValueNotifier<int>(0);
      final notification = AppNotification(
        id: 1,
        uid: 'guest',
        title: 'Lunch meal reminder',
        body: 'Soup is scheduled for lunch',
        triggeredAt: DateTime(2026, 12, 1, 13),
      );
      when(() => auth.currentUser).thenReturn(null);
      when(
        () => auth.authStateChanges(),
      ).thenAnswer((_) => const Stream<User?>.empty());
      when(() => database.notificationsRevision).thenReturn(revision);
      when(
        () => database.getAppNotifications('guest'),
      ).thenAnswer((_) async => [notification]);

      final persistence = Completer<void>();
      when(
        () => database.markAppNotificationRead('guest', 1),
      ).thenAnswer((_) => persistence.future);

      final cubit = NotificationsCubit(
        databaseService: database,
        auth: auth,
        mealApiService: mealApi,
      );
      addTearDown(() async {
        await cubit.close();
        revision.dispose();
      });
      await cubit.load();

      final markingRead = cubit.markRead(notification);

      expect(cubit.state.notifications.single.isRead, isTrue);

      persistence.complete();
      await markingRead;

      verify(() => database.markAppNotificationRead('guest', 1)).called(1);
    },
  );

  test('resolves a legacy notification through its planned meal', () async {
    final auth = _MockFirebaseAuth();
    final database = _MockLocalDatabaseService();
    final mealApi = _MockMealApiService();
    final revision = ValueNotifier<int>(0);
    final day = DateTime(2026, 12, 1, 13);
    final plannedMeal = PlannedMeal(
      idMeal: 'legacy-meal-id',
      strMeal: 'Legacy meal',
      strMealThumb: 'https://example.com/meal.jpg',
      day: day,
      slot: 'Lunch',
    );
    final notification = AppNotification(
      id: 2,
      uid: 'guest',
      title: 'Lunch meal reminder',
      body: 'Legacy meal reminder',
      triggeredAt: day,
    );
    when(() => auth.currentUser).thenReturn(null);
    when(
      () => auth.authStateChanges(),
    ).thenAnswer((_) => const Stream<User?>.empty());
    when(() => database.notificationsRevision).thenReturn(revision);
    when(
      () => database.getAppNotifications('guest'),
    ).thenAnswer((_) async => []);
    when(
      () => database.getPlannedMeal('guest', day, 'Lunch'),
    ).thenAnswer((_) async => plannedMeal);
    when(
      () => database.getCachedMealById('legacy-meal-id'),
    ).thenAnswer((_) async => null);

    final cubit = NotificationsCubit(
      databaseService: database,
      auth: auth,
      mealApiService: mealApi,
    );
    addTearDown(() async {
      await cubit.close();
      revision.dispose();
    });
    await cubit.load();

    final meal = await cubit.loadMealForNotification(notification);

    expect(meal?.idMeal, 'legacy-meal-id');
    expect(meal?.strMeal, 'Legacy meal');
    verifyNever(() => mealApi.getMealById(any()));
  });
}
