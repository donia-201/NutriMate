import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/presentation/widgets/bottom_nav.dart';

void main() {
  setUp(() => BottomNavBar.requestedTab.value = null);

  testWidgets('shows the five tabs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: BottomNavBar(currentIndex: 0, onTap: (_) {}),
        ),
      ),
    );

    for (final label in ['Home', 'Favorites', 'NutriAI', 'Planner', 'Insights']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('tapping a tab reports its index', (tester) async {
    int? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: BottomNavBar(
            currentIndex: 0,
            onTap: (index) => tapped = index,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Planner'));
    expect(tapped, 3);

    await tester.tap(find.text('Favorites'));
    expect(tapped, 1);
  });

  testWidgets('BottomNavBar.goToTab closes pushed screens and asks Home',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Builder(
                      builder: (inner) => Scaffold(
                        body: const Text('Details screen'),
                        bottomNavigationBar: BottomNavBar(
                          currentIndex: 0,
                          onTap: (index) => BottomNavBar.goToTab(inner, index),
                        ),
                      ),
                    ),
                  ),
                ),
                child: const Text('Open details'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open details'));
    await tester.pumpAndSettle();
    expect(find.text('Details screen'), findsOneWidget);

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();

    expect(find.text('Details screen'), findsNothing);
    expect(find.text('Open details'), findsOneWidget);
    expect(BottomNavBar.requestedTab.value, 4);
  });

  testWidgets('goToTab works through several pushed screens', (tester) async {
    late BuildContext deepContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const Text('One')),
                );
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (inner) {
                      deepContext = inner;
                      return const Text('Two');
                    },
                  ),
                );
              },
              child: const Text('Start'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsOneWidget);

    BottomNavBar.goToTab(deepContext, 1);
    await tester.pumpAndSettle();

    expect(find.text('Start'), findsOneWidget);
    expect(find.text('One'), findsNothing);
    expect(BottomNavBar.requestedTab.value, 1);
  });
}
