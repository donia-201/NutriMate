import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/dataresource/local_database_service.dart';
import '../../data/dataresource/meal_api_services.dart';
import '../../data/models/app_notification.dart';
import '../../data/models/meal_model.dart';
import '../../data/models/planned_meal.dart';
import 'notifications_state.dart';

class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit({
    LocalDatabaseService? databaseService,
    FirebaseAuth? auth,
    MealApiService? mealApiService,
  }) : _database = databaseService ?? LocalDatabaseService.instance,
       _auth = auth ?? FirebaseAuth.instance,
       _mealApi = mealApiService ?? MealApiService(),
       _ownsMealApi = mealApiService == null,
       super(const NotificationsState()) {
    _authSub = _auth.authStateChanges().listen((user) {
      if (isClosed) return;
      load();
    });
    _revisionListener = () {
      if (isClosed) return;
      unawaited(load());
    };
    _database.notificationsRevision.addListener(_revisionListener);
    unawaited(load());
  }

  final LocalDatabaseService _database;
  final FirebaseAuth _auth;
  final MealApiService _mealApi;
  final bool _ownsMealApi;
  StreamSubscription? _authSub;
  late final void Function() _revisionListener;

  String get _uid => _auth.currentUser?.uid ?? 'guest';

  Future<void> load() async {
    if (isClosed) return;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final notifications = await _database.getAppNotifications(_uid);
      if (isClosed) return;
      emit(
        state.copyWith(
          notifications: notifications,
          isLoading: false,
          clearError: true,
        ),
      );
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'Could not load notifications.',
        ),
      );
    }
  }

  Future<void> markRead(AppNotification notification) async {
    if (isClosed || notification.isRead) return;
    final notificationId = notification.id;
    emit(
      state.copyWith(
        notifications: state.notifications
            .map(
              (item) =>
                  (notificationId != null
                      ? item.id == notificationId
                      : identical(item, notification))
                  ? item.copyWith(isRead: true)
                  : item,
            )
            .toList(),
        clearError: true,
      ),
    );
    if (notificationId == null) return;

    try {
      await _database.markAppNotificationRead(_uid, notificationId);
    } catch (error, stackTrace) {
      if (isClosed) return;
      debugPrint('Could not mark notification as read: $error');
      debugPrintStack(stackTrace: stackTrace);
      emit(
        state.copyWith(
          notifications: state.notifications
              .map(
                (item) => item.id == notificationId
                    ? item.copyWith(isRead: false)
                    : item,
              )
              .toList(),
          errorMessage: 'Could not update this notification.',
        ),
      );
    }
  }

  Future<MealModel?> loadMealForNotification(
    AppNotification notification,
  ) async {
    if (isClosed) return null;
    try {
      var idMeal = notification.idMeal;
      PlannedMeal? plannedMeal;

      final slot = notification.slot ?? _slotFromTitle(notification.title);
      final day =
          DateTime.tryParse(notification.dayKey ?? '') ??
          notification.triggeredAt;
      if (slot != null) {
        plannedMeal = await _database.getPlannedMeal(_uid, day, slot);
        if (idMeal == null || idMeal.isEmpty) {
          idMeal = plannedMeal?.idMeal;
        }
      }

      if (idMeal == null || idMeal.isEmpty) return null;

      MealModel? cachedMeal;
      try {
        cachedMeal = await _database.getCachedMealById(idMeal);
      } on LocalDatabaseException catch (error, stackTrace) {
        debugPrint('Could not read cached meal for notification: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
      if (cachedMeal != null) return cachedMeal;

      final planned = plannedMeal;
      if (planned != null && planned.idMeal == idMeal) {
        return MealModel(
          idMeal: idMeal,
          strMeal: planned.strMeal,
          strCategory: planned.strCategory,
          strArea: planned.strArea,
          strMealThumb: planned.strMealThumb,
        );
      }

      try {
        final meal = await _mealApi.getMealById(idMeal);
        if (meal != null) return meal;
      } catch (error, stackTrace) {
        debugPrint('Could not load meal for notification: $error');
        debugPrintStack(stackTrace: stackTrace);
      }

      return null;
    } catch (error, stackTrace) {
      debugPrint('Could not resolve notification meal: $error');
      debugPrintStack(stackTrace: stackTrace);
      return null;
    }
  }

  String? _slotFromTitle(String title) {
    for (final slot in const ['Breakfast', 'Lunch', 'Dinner']) {
      if (title.toLowerCase().contains(slot.toLowerCase())) return slot;
    }
    return null;
  }

  Future<void> markAllRead() async {
    try {
      await _database.markAllAppNotificationsRead(_uid);
      if (isClosed) return;
      await load();
    } catch (_) {
      if (isClosed) return;
      emit(
        state.copyWith(errorMessage: 'Could not mark notifications as read.'),
      );
    }
  }

  @override
  Future<void> close() async {
    _database.notificationsRevision.removeListener(_revisionListener);
    await _authSub?.cancel();
    if (_ownsMealApi) _mealApi.dispose();
    return super.close();
  }
}
