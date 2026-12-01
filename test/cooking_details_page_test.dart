import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/data/models/meal_model.dart';
import 'package:nutri_mate/presentation/pages/cooking_details_page.dart';
import 'package:nutri_mate/presentation/widgets/bottom_nav.dart';
import 'package:nutri_mate/presentation/widgets/meal_video_player.dart';

MealModel _meal({
  int ingredientCount = 2,
  String? instructions,
  String? youtube,
}) => MealModel(
  idMeal: '1',
  strMeal: 'Test Stew',
  strMealThumb: '',
  strInstructions: instructions,
  strYoutube: youtube,
  detailsLoaded: instructions != null,
  ingredients: [
    for (var i = 1; i <= ingredientCount; i++)
      MealIngredient(name: 'Ingredient $i', measure: '$i cup'),
  ],
);

Future<void> _pump(WidgetTester tester, MealModel meal) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(home: CookingDetailsPage(meal: meal)));
  await tester.pump();
}

void main() {
  setUp(() => BottomNavBar.requestedTab.value = null);

  testWidgets('shows ingredients with their quantities', (tester) async {
    await _pump(tester, _meal(instructions: 'Cook it.'));

    expect(find.text('Ingredients'), findsOneWidget);
    expect(find.text('Ingredient 1'), findsOneWidget);
    expect(find.text('1 cup'), findsOneWidget);
  });

  testWidgets('shows only 3 ingredients until See all is pressed',
      (tester) async {
    await _pump(tester, _meal(ingredientCount: 5, instructions: 'Cook it.'));

    expect(find.text('Ingredient 3'), findsOneWidget);
    expect(find.text('Ingredient 4'), findsNothing);
    expect(find.text('See all (5)'), findsOneWidget);

    await tester.tap(find.text('See all (5)'));
    await tester.pump();

    expect(find.text('Ingredient 5'), findsOneWidget);
    expect(find.text('Show less'), findsOneWidget);
  });

  testWidgets('steps are numbered and expand when tapped', (tester) async {
    await _pump(
      tester,
      _meal(
        instructions:
            'Chop the onions finely and set them aside.\n'
            'Fry the onions until golden brown in a pan.',
      ),
    );

    expect(find.textContaining('1  Chop the onions'), findsOneWidget);
    expect(find.textContaining('2  Fry the onions'), findsOneWidget);
    // Full text is hidden until the step is opened.
    expect(find.text('Chop the onions finely and set them aside.'), findsNothing);

    await tester.tap(find.textContaining('1  Chop the onions'));
    await tester.pumpAndSettle();

    expect(find.text('Chop the onions finely and set them aside.'),
        findsOneWidget);
  });

  testWidgets('"STEP 1" label lines are not shown as steps', (tester) async {
    await _pump(
      tester,
      _meal(instructions: 'STEP 1\nBoil the water.\nSTEP 2\nAdd the pasta.'),
    );

    expect(find.textContaining('1  Boil the water'), findsOneWidget);
    expect(find.textContaining('2  Add the pasta'), findsOneWidget);
    expect(find.textContaining('3  '), findsNothing);
  });

  testWidgets('shows empty messages when there is no data', (tester) async {
    await _pump(tester, _meal(ingredientCount: 0));

    expect(
      find.text('Ingredient details are not available for this recipe.'),
      findsOneWidget,
    );
    expect(
      find.text('Cooking instructions are not available for this recipe.'),
      findsOneWidget,
    );
  });

  testWidgets('no video player when the meal has no video', (tester) async {
    await _pump(tester, _meal(instructions: 'Cook it.'));

    expect(find.byType(MealVideoPlayer), findsNothing);
  });

  testWidgets('bottom bar tap goes back to Home with the chosen tab',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      CookingDetailsPage(meal: _meal(instructions: 'Cook.')),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text("Let's get cooking"), findsOneWidget);

    await tester.tap(find.text('Planner'));
    await tester.pumpAndSettle();

    expect(find.text("Let's get cooking"), findsNothing);
    expect(BottomNavBar.requestedTab.value, 3);
  });

  group('MealVideoPlayer.idFromUrl', () {
    test('returns the id of a YouTube link', () {
      expect(
        MealVideoPlayer.idFromUrl('https://www.youtube.com/watch?v=4aZr5hZXP_s'),
        '4aZr5hZXP_s',
      );
    });

    test('returns null for empty or missing links', () {
      expect(MealVideoPlayer.idFromUrl(null), isNull);
      expect(MealVideoPlayer.idFromUrl('   '), isNull);
    });
  });
}
