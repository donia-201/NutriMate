import 'package:flutter_test/flutter_test.dart';
import 'package:nutri_mate/core/services/meal_reminder_payload.dart';

void main() {
  test('round trips the meal ID and ISO day key', () {
    final payload = MealReminderPayload(
      slot: 'Lunch',
      day: DateTime(2026, 12, 1),
      idMeal: '52772',
    );

    final parsed = MealReminderPayload.parse(payload.toPayload());

    expect(parsed?.slot, 'Lunch');
    expect(parsed?.day, DateTime(2026, 12, 1));
    expect(parsed?.idMeal, '52772');
  });

  test('parses legacy payloads without a meal ID', () {
    final parsed = MealReminderPayload.parse(
      'meal:Breakfast:2026-12-01T00:00:00.000',
    );

    expect(parsed?.slot, 'Breakfast');
    expect(parsed?.day, DateTime(2026, 12, 1));
    expect(parsed?.idMeal, isNull);
  });

  test('rejects malformed reminder payloads', () {
    expect(MealReminderPayload.parse('other:Lunch:2026-12-01'), isNull);
    expect(MealReminderPayload.parse('meal:Lunch:not-a-date'), isNull);
  });
}
