class MealReminderPayload {
  const MealReminderPayload({
    required this.slot,
    required this.day,
    this.idMeal,
  });

  final String slot;
  final DateTime day;
  final String? idMeal;

  String toPayload() {
    final dayKey = DateTime(day.year, day.month, day.day).toIso8601String();
    final mealId = idMeal;
    return 'meal:$slot:$dayKey${mealId == null ? '' : ':$mealId'}';
  }

  static MealReminderPayload? parse(String? payload) {
    if (payload == null) return null;
    final firstSeparator = payload.indexOf(':');
    final secondSeparator = payload.indexOf(':', firstSeparator + 1);
    if (firstSeparator < 0 ||
        secondSeparator < 0 ||
        payload.substring(0, firstSeparator) != 'meal') {
      return null;
    }

    final slot = payload.substring(firstSeparator + 1, secondSeparator);
    if (slot.isEmpty) return null;

    var dayKey = payload.substring(secondSeparator + 1);
    String? idMeal;
    final lastSeparator = dayKey.lastIndexOf(':');
    if (lastSeparator >= 0) {
      final candidateId = dayKey.substring(lastSeparator + 1);
      final candidateDayKey = dayKey.substring(0, lastSeparator);
      if (RegExp(r'^\d+$').hasMatch(candidateId) &&
          DateTime.tryParse(candidateDayKey) != null) {
        idMeal = candidateId;
        dayKey = candidateDayKey;
      }
    }

    final day = DateTime.tryParse(dayKey);
    if (day == null) return null;
    return MealReminderPayload(slot: slot, day: day, idMeal: idMeal);
  }
}
