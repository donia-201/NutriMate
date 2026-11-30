import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nutri_mate/core/guest_guard.dart';

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

void main() {
  late _MockFirebaseAuth auth;

  setUp(() => auth = _MockFirebaseAuth());

  test('no signed-in user counts as a guest', () {
    when(() => auth.currentUser).thenReturn(null);
    expect(isGuestUser(auth), isTrue);
  });

  test('anonymous user counts as a guest', () {
    final user = _MockUser();
    when(() => user.isAnonymous).thenReturn(true);
    when(() => auth.currentUser).thenReturn(user);
    expect(isGuestUser(auth), isTrue);
  });

  test('a registered user is not a guest', () {
    final user = _MockUser();
    when(() => user.isAnonymous).thenReturn(false);
    when(() => auth.currentUser).thenReturn(user);
    expect(isGuestUser(auth), isFalse);
  });
}