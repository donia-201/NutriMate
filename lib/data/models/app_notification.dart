class AppNotification {
  final int? id;
  final String uid;
  final String title;
  final String body;
  final DateTime triggeredAt;
  final bool isRead;
  final String? idMeal;
  final String? slot;
  final String? dayKey;

  const AppNotification({
    this.id,
    required this.uid,
    required this.title,
    required this.body,
    required this.triggeredAt,
    this.isRead = false,
    this.idMeal,
    this.slot,
    this.dayKey,
  });

  Map<String, Object?> toDbMap() => {
    'uid': uid,
    'title': title,
    'body': body,
    'triggeredAt': triggeredAt.millisecondsSinceEpoch,
    'isRead': isRead ? 1 : 0,
    'idMeal': idMeal,
    'slot': slot,
    'dayKey': dayKey,
  };

  factory AppNotification.fromDbMap(Map<String, Object?> map) {
    return AppNotification(
      id: map['id'] as int?,
      uid: (map['uid'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      body: (map['body'] ?? '').toString(),
      triggeredAt: DateTime.fromMillisecondsSinceEpoch(
        (map['triggeredAt'] as int?) ?? 0,
      ),
      isRead: ((map['isRead'] as int?) ?? 0) == 1,
      idMeal: map['idMeal']?.toString(),
      slot: map['slot']?.toString(),
      dayKey: map['dayKey']?.toString(),
    );
  }

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    uid: uid,
    title: title,
    body: body,
    triggeredAt: triggeredAt,
    isRead: isRead ?? this.isRead,
    idMeal: idMeal,
    slot: slot,
    dayKey: dayKey,
  );
}
