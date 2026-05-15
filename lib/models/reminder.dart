class Reminder {
  const Reminder({
    required this.id,
    required this.itemId,
    required this.scheduledFor,
    required this.offsetDays,
    required this.notificationId,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String itemId;
  final DateTime scheduledFor;
  final int offsetDays;
  final String? notificationId;
  final String status;
  final DateTime createdAt;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'itemId': itemId,
      'scheduledFor': scheduledFor.toIso8601String(),
      'offsetDays': offsetDays,
      'notificationId': notificationId,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Reminder.fromMap(Map<String, Object?> map) {
    return Reminder(
      id: map['id'] as String,
      itemId: map['itemId'] as String,
      scheduledFor: DateTime.parse(map['scheduledFor'] as String),
      offsetDays: map['offsetDays'] as int,
      notificationId: map['notificationId'] as String?,
      status: map['status'] as String,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }

  Map<String, Object?> toJson() => toMap();

  factory Reminder.fromJson(Map<String, Object?> json) {
    return Reminder.fromMap(json);
  }
}
