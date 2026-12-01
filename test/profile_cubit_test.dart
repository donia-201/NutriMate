import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nutri_mate/core/services/meal_notification_service.dart';
import 'package:nutri_mate/presentation/cubit/profile_cubit.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_prefs.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

class _MockUserInfo extends Mock implements UserInfo {}

class _MockMealNotificationService extends Mock
    implements MealNotificationService {}

class _FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  _FakePathProvider(this.path);
  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;
}

User _user(
    String uid, {
      String? name,
      String? email,
      List<UserInfo> providers = const [],
    }) {
  final user = _MockUser();
  when(() => user.uid).thenReturn(uid);
  when(() => user.displayName).thenReturn(name);
  when(() => user.email).thenReturn(email);
  when(() => user.providerData).thenReturn(providers);
  return user;
}

UserInfo _provider(String id) {
  final info = _MockUserInfo();
  when(() => info.providerId).thenReturn(id);
  return info;
}

void main() {
  late Directory tmp;
  late Directory docs;
  late _MockFirebaseAuth auth;
  late _MockMealNotificationService notifications;
  User? current;
  final opened = <ProfileCubit>[];

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('profile_test_');
    docs = Directory('${tmp.path}/docs')..createSync();
    PathProviderPlatform.instance = _FakePathProvider(docs.path);

    current = null;
    auth = _MockFirebaseAuth();
    notifications = _MockMealNotificationService();
    when(() => auth.currentUser).thenAnswer((_) => current);
    when(() => auth.userChanges()).thenAnswer((_) => const Stream.empty());
  });

  tearDown(() async {
    for (final cubit in opened) {
      await cubit.close();
    }
    opened.clear();
    tmp.deleteSync(recursive: true);
  });

  ProfileCubit makeCubit(SharedPreferencesWithCache prefs) {
    final cubit = ProfileCubit(
      prefs,
      auth: auth,
      notificationService: notifications,
    );
    opened.add(cubit);
    return cubit;
  }

  File pic(String name) =>
      File('${tmp.path}/$name')..writeAsBytesSync([1, 2, 3, 4]);


  test('loads the default reminder times', () async {
    final prefs = await makeTestPrefs();
    final cubit = ProfileCubit(
      prefs,
      auth: auth,
      notificationService: notifications,
    );

    expect(cubit.state.reminderTimes, {
      'Breakfast': const TimeOfDay(hour: 8, minute: 0),
      'Lunch': const TimeOfDay(hour: 13, minute: 0),
      'Dinner': const TimeOfDay(hour: 19, minute: 0),
    });

    await cubit.close();
  });

  test('persists a selected reminder time and updates the service', () async {
    const selectedTime = TimeOfDay(hour: 14, minute: 35);
    when(
          () => notifications.setReminderTime('Lunch', selectedTime),
    ).thenAnswer((_) async => true);
    final prefs = await makeTestPrefs();
    final cubit = ProfileCubit(
      prefs,
      auth: auth,
      notificationService: notifications,
    );

    final available = await cubit.setReminderTime('Lunch', selectedTime);

    expect(available, isTrue);
    expect(cubit.state.reminderTimes['Lunch'], selectedTime);
    expect(prefs.getInt(ProfileCubit.lunchReminderTimeKey), 14 * 60 + 35);
    verify(
          () => notifications.setReminderTime('Lunch', selectedTime),
    ).called(1);

    await cubit.close();
  });

  test('turns reminders off when permission is no longer available', () async {
    const selectedTime = TimeOfDay(hour: 9, minute: 15);
    when(
          () => notifications.setReminderTime('Breakfast', selectedTime),
    ).thenAnswer((_) async => false);
    final prefs = await makeTestPrefs(
      initial: {ProfileCubit.notificationsKey: true},
    );
    final cubit = ProfileCubit(
      prefs,
      auth: auth,
      notificationService: notifications,
    );

    await cubit.setReminderTime('Breakfast', selectedTime);

    expect(cubit.state.notificationsEnabled, isFalse);
    expect(prefs.getBool(ProfileCubit.notificationsKey), isFalse);

    await cubit.close();
  });

  test('does not emit after closing during reminder rescheduling', () async {
    const selectedTime = TimeOfDay(hour: 20, minute: 5);
    final serviceCalled = Completer<void>();
    final rescheduling = Completer<bool>();
    when(
          () => notifications.setReminderTime('Dinner', selectedTime),
    ).thenAnswer((_) {
      serviceCalled.complete();
      return rescheduling.future;
    });
    final prefs = await makeTestPrefs();
    final cubit = ProfileCubit(
      prefs,
      auth: auth,
      notificationService: notifications,
    );

    final update = cubit.setReminderTime('Dinner', selectedTime);
    await serviceCalled.future;
    await cubit.close();
    rescheduling.complete(true);

    expect(await update, isTrue);
  });


  group('nameFor', () {
    test('uses the display name first', () {
      final user = _user('u', name: '  Habiba ', email: 'x@y.com');
      expect(ProfileCubit.nameFor(user), 'Habiba');
    });

    test('falls back to the email prefix', () {
      final user = _user('u', name: '', email: 'habiba@mail.com');
      expect(ProfileCubit.nameFor(user), 'habiba');
    });

    test('falls back to Guest', () {
      expect(ProfileCubit.nameFor(null), 'Guest');
      expect(ProfileCubit.nameFor(_user('u', email: 'no-at-sign')), 'Guest');
    });
  });

  group('canChangePassword', () {
    test('true only for email + password accounts', () async {
      final prefs = await makeTestPrefs();

      current = _user('a', providers: [_provider('password')]);
      expect(makeCubit(prefs).canChangePassword, isTrue);

      current = _user('b', providers: [_provider('google.com')]);
      expect(makeCubit(prefs).canChangePassword, isFalse);

      current = null;
      expect(makeCubit(prefs).canChangePassword, isFalse);
    });
  });

  group('save', () {
    test('updates the display name, prefs and state', () async {
      final user = _user('a', email: 'habiba@mail.com');
      when(() => user.updateDisplayName('Habiba N')).thenAnswer((_) async {});
      when(() => user.reload()).thenAnswer((_) async {});
      current = user;
      final prefs = await makeTestPrefs();
      final cubit = makeCubit(prefs);

      await cubit.save(name: 'Habiba N', dietary: 'Vegan', calorieGoal: 1800);

      verify(() => user.updateDisplayName('Habiba N')).called(1);
      verify(() => user.reload()).called(1);
      expect(cubit.state.name, 'Habiba N');
      expect(cubit.state.dietary, 'Vegan');
      expect(cubit.state.calorieGoal, 1800);
      expect(prefs.getString('dietary'), 'Vegan');
      expect(prefs.getInt('calorieGoal'), 1800);
    });

    test('does not touch Firebase when the name is unchanged', () async {
      final user = _user('a', name: 'Habiba');
      current = user;
      final cubit = makeCubit(await makeTestPrefs());

      await cubit.save(name: 'Habiba', dietary: 'None', calorieGoal: 2200);

      verifyNever(() => user.updateDisplayName(any()));
      expect(cubit.state.calorieGoal, 2200);
    });
  });

  test('setDarkMode saves the mode and emits it', () async {
    final prefs = await makeTestPrefs();
    final cubit = makeCubit(prefs);

    await cubit.setDarkMode(true);

    expect(cubit.state.themeMode, ThemeMode.dark);
    expect(prefs.getString('themeMode'), 'dark');
  });

  test(
    'disabling meal notifications updates the service and profile state',
    () async {
      final prefs = await makeTestPrefs(
        initial: {ProfileCubit.notificationsKey: true},
      );
      when(
        () => notifications.setEnabled(false),
      ).thenAnswer((_) async => false);
      final cubit = makeCubit(prefs);

      final enabled = await cubit.setNotificationsEnabled(false);

      expect(enabled, isFalse);
      expect(cubit.state.notificationsEnabled, isFalse);
      expect(prefs.getBool(ProfileCubit.notificationsKey), isFalse);
      verify(() => notifications.setEnabled(false)).called(1);
    },
  );

  group('profile photo', () {
    test('starts without a photo', () async {
      current = _user('a');
      expect(makeCubit(await makeTestPrefs()).state.photoPath, isNull);
    });

    test('setPhoto copies the image into the app folder', () async {
      current = _user('a');
      final cubit = makeCubit(await makeTestPrefs());
      final picked = pic('picked.jpg');

      await cubit.setPhoto(picked);

      final saved = cubit.state.photoPath!;
      expect(saved, isNot(picked.path));
      expect(saved.startsWith(docs.path), isTrue);
      expect(File(saved).readAsBytesSync(), [1, 2, 3, 4]);
    });

    test('is restored after the cubit is recreated', () async {
      current = _user('a');
      final prefs = await makeTestPrefs();
      final first = makeCubit(prefs);
      await first.setPhoto(pic('picked.jpg'));

      final second = makeCubit(prefs);

      expect(second.state.photoPath, first.state.photoPath);
    });

    test('each account keeps its own photo', () async {
      final prefs = await makeTestPrefs();

      current = _user('a');
      final a = makeCubit(prefs);
      await a.setPhoto(pic('a.jpg'));
      final photoA = a.state.photoPath;

      current = _user('b');
      expect(makeCubit(prefs).state.photoPath, isNull);

      current = _user('a');
      expect(makeCubit(prefs).state.photoPath, photoA);
    });

    test('switching accounts updates the photo live', () async {
      final controller = StreamController<User?>();
      addTearDown(controller.close);
      when(() => auth.userChanges()).thenAnswer((_) => controller.stream);

      final userA = _user('a');
      current = userA;
      final cubit = makeCubit(await makeTestPrefs());
      await cubit.setPhoto(pic('a.jpg'));
      final photoA = cubit.state.photoPath;

      final userB = _user('b');
      current = userB;
      controller.add(userB);
      await pumpEventQueue();
      expect(cubit.state.photoPath, isNull);

      current = userA;
      controller.add(userA);
      await pumpEventQueue();
      expect(cubit.state.photoPath, photoA);
    });

    test('a new photo replaces and deletes the old file', () async {
      current = _user('a');
      final cubit = makeCubit(await makeTestPrefs());

      await cubit.setPhoto(pic('1.jpg'));
      final first = cubit.state.photoPath!;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await cubit.setPhoto(pic('2.jpg'));
      final second = cubit.state.photoPath!;

      expect(second, isNot(first));
      expect(File(first).existsSync(), isFalse);
      expect(File(second).existsSync(), isTrue);
    });

    test('ignores setPhoto when nobody is signed in', () async {
      final cubit = makeCubit(await makeTestPrefs());

      await cubit.setPhoto(pic('x.jpg'));

      expect(cubit.state.photoPath, isNull);
      expect(docs.listSync(), isEmpty);
    });

    test('drops the photo when the file no longer exists', () async {
      current = _user('a');
      final prefs = await makeTestPrefs();
      final first = makeCubit(prefs);
      await first.setPhoto(pic('a.jpg'));
      File(first.state.photoPath!).deleteSync();

      expect(makeCubit(prefs).state.photoPath, isNull);
    });
  });
}
