import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nutri_mate/core/services/meal_notification_service.dart';
import 'package:nutri_mate/presentation/cubit/profile_cubit.dart';
import 'package:nutri_mate/presentation/pages/edit_profile_screen.dart';

import 'helpers/test_prefs.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

class _MockUserInfo extends Mock implements UserInfo {}

class _MockNotifications extends Mock implements MealNotificationService {}

User _user({String? name, bool withPassword = false}) {
  final user = _MockUser();
  final info = _MockUserInfo();
  when(() => info.providerId).thenReturn('password');
  when(() => user.uid).thenReturn('u1');
  when(() => user.displayName).thenReturn(name);
  when(() => user.email).thenReturn('habiba@mail.com');
  when(() => user.providerData).thenReturn(withPassword ? [info] : []);
  return user;
}

Future<ProfileCubit> _cubit({User? user}) async {
  final auth = _MockFirebaseAuth();
  when(() => auth.currentUser).thenReturn(user);
  when(() => auth.userChanges()).thenAnswer((_) => const Stream.empty());
  return ProfileCubit(
    await makeTestPrefs(),
    auth: auth,
    notificationService: _MockNotifications(),
  );
}

/// الصفحة بتتفتح بـ push عشان Navigator.pop بعد الحفظ يشتغل صح.
Widget _app(ProfileCubit cubit) => BlocProvider.value(
  value: cubit,
  child: MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EditProfileScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester, ProfileCubit cubit) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(_app(cubit));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  late ProfileCubit cubit;

  tearDown(() => cubit.close());

  testWidgets('shows the saved name and calorie goal', (tester) async {
    cubit = await _cubit(user: _user(name: 'Habiba'));
    await _open(tester, cubit);

    expect(find.widgetWithText(TextField, 'Habiba'), findsOneWidget);
    expect(find.widgetWithText(TextField, '2000'), findsOneWidget);
  });

  testWidgets('shows the default avatar when there is no photo', (tester) async {
    cubit = await _cubit(user: _user(name: 'Habiba'));
    await _open(tester, cubit);

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundImage, isNull);
    expect(find.byIcon(Icons.person_outline), findsOneWidget);
  });

  testWidgets('hides password fields for accounts without a password', (
      tester,
      ) async {
    cubit = await _cubit(user: _user(name: 'Habiba'));
    await _open(tester, cubit);

    expect(find.text('Current password'), findsNothing);
    expect(find.text('New password (optional)'), findsNothing);
  });

  testWidgets('shows password fields for email + password accounts', (
      tester,
      ) async {
    cubit = await _cubit(user: _user(name: 'Habiba', withPassword: true));
    await _open(tester, cubit);

    expect(find.text('Current password'), findsOneWidget);
    expect(find.text('New password (optional)'), findsOneWidget);
    expect(find.text('Confirm new password'), findsOneWidget);
  });

  testWidgets('validates an empty name and a bad calorie goal', (tester) async {
    cubit = await _cubit(user: _user(name: 'Habiba'));
    await _open(tester, cubit);

    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.enterText(find.byType(TextField).at(1), '100');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Enter a number between 500 and 10000'), findsOneWidget);
    expect(cubit.state.calorieGoal, 2000);
  });

  testWidgets('validates the password fields', (tester) async {
    cubit = await _cubit(user: _user(name: 'Habiba', withPassword: true));
    await _open(tester, cubit);

    // الترتيب: name, current, new, confirm, calories
    await tester.enterText(find.byType(TextField).at(2), 'abcdef');
    await tester.enterText(find.byType(TextField).at(3), 'abcdeg');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter your current password to change it'),
      findsOneWidget,
    );
    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  testWidgets('saves valid changes, shows a message and closes', (
      tester,
      ) async {
    cubit = await _cubit(); // من غير يوزر: مفيش نداءات Firebase
    await _open(tester, cubit);

    await tester.enterText(find.byType(TextField).at(0), 'New Name');
    await tester.enterText(find.byType(TextField).at(1), '1800');
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(cubit.state.name, 'New Name');
    expect(cubit.state.calorieGoal, 1800);
    expect(find.text('Profile changes saved'), findsOneWidget);
    expect(find.text('Edit Profile'), findsNothing); // رجعنا للصفحة اللي قبلها
  });

  testWidgets('Cancel closes the page without saving', (tester) async {
    cubit = await _cubit(user: _user(name: 'Habiba'));
    await _open(tester, cubit);

    await tester.enterText(find.byType(TextField).at(1), '1500');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Profile'), findsNothing);
    expect(cubit.state.calorieGoal, 2000);
  });
}