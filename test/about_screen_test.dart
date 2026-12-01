import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/presentation/pages/about_screen.dart';

void main() {
  testWidgets('About shows the app description, version and developers',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text('NutriMate'), findsOneWidget);
    expect(find.text('Version'), findsOneWidget);
    expect(find.text('1.0.0'), findsOneWidget);
    expect(find.text('Developers'), findsOneWidget);
    expect(find.text('Donia Afify'), findsOneWidget);
    expect(find.text('Habiba Ragab'), findsOneWidget);
    expect(find.text('Mariam Alaa'), findsOneWidget);
  });

  test('developer list has the three team members', () {
    expect(AboutScreen.developers, [
      'Donia Afify',
      'Habiba Ragab',
      'Mariam Alaa',
    ]);
  });
}
