import 'dart:convert';

class StayOnItem {
  StayOnItem({
    required this.id,
    required this.name,
    String? categoryId,
    String? assignedPersonId,
    String? type,
    DateTime? date,
    List<int>? reminderOffsets,
    this.notes,
    String? status,
    bool? isRecurring,
    this.recurringInterval,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.archivedAt,
    String? category,
    DateTime? expiryDate,
    String? reminder,
    List<String>? reminders,
    this.dateLabel,
    String? assignedTo,
    String? assignedToId,
    String? assignedToName,
    this.attachmentName,
    this.attachmentType,
    this.attachmentPath,
    this.purchaseDate,
    this.warrantyEndDate,
    this.price,
    bool? isDone,
    this.completedAt,
    this.renewedAt,
  }) : categoryId = categoryId ?? category ?? 'custom',
       assignedPersonId = assignedPersonId ?? assignedToId,
       type = type ?? _typeFromDateLabel(dateLabel),
       date = date ?? expiryDate ?? DateTime.now(),
       reminderOffsets =
           reminderOffsets ??
           _offsetsFromReminderLabels(reminders ?? <String?>[reminder]),
       status = status ?? 'active',
       isRecurring = isRecurring ?? false,
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? createdAt ?? DateTime.now(),
       _legacyCategory = category,
       _legacyReminder = reminder,
       _legacyReminders = reminders,
       assignedTo = assignedTo ?? assignedToName,
       assignedToId = assignedToId ?? assignedPersonId,
       assignedToName = assignedToName ?? assignedTo,
       isDone = isDone ?? false;

  final String id;
  final String name;
  final String categoryId;
  final String? assignedPersonId;
  final String type;
  final DateTime date;
  final List<int> reminderOffsets;
  final String? notes;
  final String status;
  final bool isRecurring;
  final String? recurringInterval;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? archivedAt;

  final String? dateLabel;
  final String? assignedTo;
  final String? assignedToId;
  final String? assignedToName;
  final String? attachmentName;
  final String? attachmentType;
  final String? attachmentPath;
  final DateTime? purchaseDate;
  final DateTime? warrantyEndDate;
  final double? price;
  final bool isDone;
  final DateTime? completedAt;
  final DateTime? renewedAt;
  final String? _legacyCategory;
  final String? _legacyReminder;
  final List<String>? _legacyReminders;

  String get category => _legacyCategory ?? categoryId;
  DateTime get expiryDate => date;
  DateTime get importantDate => date;
  String get reminder => reminderList.isEmpty ? '' : reminderList.first;

  List<String> get reminders => reminderList;

  List<String> get reminderList {
    final legacy = (_legacyReminders ?? const <String>[])
        .map((reminder) => reminder.trim())
        .where((reminder) => reminder.isNotEmpty)
        .toList();
    if (legacy.isNotEmpty) {
      return legacy;
    }
    if ((_legacyReminder ?? '').trim().isNotEmpty) {
      return [_legacyReminder!.trim()];
    }
    return reminderOffsets.map(_labelForOffset).toList();
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'categoryId': categoryId,
      'assignedPersonId': assignedPersonId,
      'type': type,
      'date': date.toIso8601String(),
      'reminderOffsets': jsonEncode(reminderOffsets),
      'notes': notes,
      'price': price,
      'status': status,
      'isRecurring': isRecurring ? 1 : 0,
      'recurringInterval': recurringInterval,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'archivedAt': archivedAt?.toIso8601String(),
    };
  }

  factory StayOnItem.fromMap(Map<String, Object?> map) {
    return StayOnItem(
      id: map['id'] as String,
      name: map['name'] as String,
      categoryId: map['categoryId'] as String,
      assignedPersonId: map['assignedPersonId'] as String?,
      type: map['type'] as String,
      date: DateTime.parse(map['date'] as String),
      reminderOffsets: _decodeOffsets(map['reminderOffsets']),
      notes: map['notes'] as String?,
      price: (map['price'] as num?)?.toDouble(),
      status: map['status'] as String? ?? 'active',
      isRecurring: (map['isRecurring'] as int? ?? 0) == 1,
      recurringInterval: map['recurringInterval'] as String?,
      createdAt: DateTime.parse(map['createdAt'] as String),
      updatedAt: DateTime.parse(map['updatedAt'] as String),
      archivedAt: _optionalDateTime(map['archivedAt']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      ...toMap(),
      'reminderOffsets': reminderOffsets,
      'category': category,
      'expiryDate': date.toIso8601String(),
      'reminder': reminder,
      'reminders': reminderList,
      'dateLabel': dateLabel,
      'assignedTo': assignedTo,
      'assignedToId': assignedToId,
      'assignedToName': assignedToName,
      'attachmentName': attachmentName,
      'attachmentType': attachmentType,
      'attachmentPath': attachmentPath,
      'purchaseDate': purchaseDate?.toIso8601String(),
      'warrantyEndDate': warrantyEndDate?.toIso8601String(),
      'price': price,
      'isDone': isDone,
      'completedAt': completedAt?.toIso8601String(),
      'renewedAt': renewedAt?.toIso8601String(),
    };
  }

  factory StayOnItem.fromJson(Map<String, Object?> json) {
    if (json.containsKey('categoryId') && json.containsKey('date')) {
      return StayOnItem(
        id: json['id'] as String,
        name: json['name'] as String,
        categoryId: json['categoryId'] as String,
        assignedPersonId: json['assignedPersonId'] as String?,
        type: json['type'] as String? ?? 'expiry',
        date: DateTime.parse(json['date'] as String),
        reminderOffsets: _decodeOffsets(json['reminderOffsets']),
        notes: json['notes'] as String?,
        price: (json['price'] as num?)?.toDouble(),
        status: json['status'] as String? ?? 'active',
        isRecurring: _boolValue(json['isRecurring']),
        recurringInterval: json['recurringInterval'] as String?,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        archivedAt: _optionalDateTime(json['archivedAt']),
      );
    }

    final createdAt = _optionalDateTime(json['createdAt']) ?? DateTime.now();
    final legacyReminders = _stringList(json['reminders']);
    final legacyReminder = json['reminder'] as String?;
    return StayOnItem(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String? ?? 'Custom',
      expiryDate: DateTime.parse(json['expiryDate'] as String),
      reminder: legacyReminder,
      reminders: legacyReminders,
      dateLabel: json['dateLabel'] as String?,
      assignedTo: json['assignedTo'] as String?,
      assignedToId: json['assignedToId'] as String?,
      assignedToName:
          json['assignedToName'] as String? ?? json['assignedTo'] as String?,
      notes: json['notes'] as String?,
      attachmentName: json['attachmentName'] as String?,
      attachmentType: json['attachmentType'] as String?,
      attachmentPath: json['attachmentPath'] as String?,
      purchaseDate: _optionalDateTime(json['purchaseDate']),
      warrantyEndDate: _optionalDateTime(json['warrantyEndDate']),
      price: (json['price'] as num?)?.toDouble(),
      isDone: json['isDone'] as bool? ?? false,
      completedAt: _optionalDateTime(json['completedAt']),
      renewedAt: _optionalDateTime(json['renewedAt']),
      createdAt: createdAt,
      updatedAt: _optionalDateTime(json['updatedAt']) ?? createdAt,
    );
  }

  StayOnItem copyWith({
    String? id,
    String? name,
    String? categoryId,
    String? assignedPersonId,
    String? type,
    DateTime? date,
    List<int>? reminderOffsets,
    String? notes,
    String? status,
    bool? isRecurring,
    String? recurringInterval,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? archivedAt,
    String? category,
    DateTime? expiryDate,
    String? reminder,
    List<String>? reminders,
    String? dateLabel,
    String? assignedTo,
    String? assignedToId,
    String? assignedToName,
    String? attachmentName,
    String? attachmentType,
    String? attachmentPath,
    DateTime? purchaseDate,
    DateTime? warrantyEndDate,
    double? price,
    bool? isDone,
    DateTime? completedAt,
    DateTime? renewedAt,
  }) {
    return StayOnItem(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      assignedPersonId: assignedPersonId ?? this.assignedPersonId,
      type: type ?? this.type,
      date: date ?? expiryDate ?? this.date,
      reminderOffsets: reminderOffsets ?? this.reminderOffsets,
      notes: notes ?? this.notes,
      price: price ?? this.price,
      status: status ?? this.status,
      isRecurring: isRecurring ?? this.isRecurring,
      recurringInterval: recurringInterval ?? this.recurringInterval,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      archivedAt: archivedAt ?? this.archivedAt,
      category: category ?? _legacyCategory,
      reminder: reminder ?? _legacyReminder,
      reminders: reminders ?? _legacyReminders,
      dateLabel: dateLabel ?? this.dateLabel,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedToId: assignedToId ?? this.assignedToId,
      assignedToName: assignedToName ?? this.assignedToName,
      attachmentName: attachmentName ?? this.attachmentName,
      attachmentType: attachmentType ?? this.attachmentType,
      attachmentPath: attachmentPath ?? this.attachmentPath,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      warrantyEndDate: warrantyEndDate ?? this.warrantyEndDate,
      isDone: isDone ?? this.isDone,
      completedAt: completedAt ?? this.completedAt,
      renewedAt: renewedAt ?? this.renewedAt,
    );
  }

  static String _typeFromDateLabel(String? label) {
    final normalized = (label ?? '').toLowerCase();
    if (normalized.contains('renew')) {
      return 'renewal';
    }
    if (normalized.contains('due') || normalized.contains('billing')) {
      return 'due';
    }
    return 'expiry';
  }

  static List<int> _decodeOffsets(Object? value) {
    if (value is List) {
      return value.whereType<num>().map((offset) => offset.toInt()).toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      final decoded = jsonDecode(value) as List<dynamic>;
      return decoded.whereType<num>().map((offset) => offset.toInt()).toList();
    }
    return const [7];
  }

  static List<int> _offsetsFromReminderLabels(List<String?> labels) {
    final offsets =
        labels.map(_offsetFromLabel).whereType<int>().toSet().toList()..sort();
    return offsets.isEmpty ? const [7] : offsets;
  }

  static int? _offsetFromLabel(String? label) {
    final normalized = (label ?? '').trim().toLowerCase();
    if (normalized.isEmpty || normalized == 'on the day') {
      return 0;
    }
    final dayMatch = RegExp(
      r'^(\d+)\s+day[s]?\s+before$',
    ).firstMatch(normalized);
    if (dayMatch != null) {
      return int.tryParse(dayMatch.group(1)!);
    }
    final weekMatch = RegExp(
      r'^(\d+)\s+week[s]?\s+before$',
    ).firstMatch(normalized);
    if (weekMatch != null) {
      final weeks = int.tryParse(weekMatch.group(1)!);
      return weeks == null ? null : weeks * 7;
    }
    final monthMatch = RegExp(
      r'^(\d+)\s+month[s]?\s+before$',
    ).firstMatch(normalized);
    if (monthMatch != null) {
      final months = int.tryParse(monthMatch.group(1)!);
      return months == null ? null : months * 30;
    }
    return null;
  }

  static String _labelForOffset(int offset) {
    if (offset == 0) {
      return 'On the day';
    }
    if (offset == 1) {
      return '1 day before';
    }
    return '$offset days before';
  }

  static DateTime? _optionalDateTime(Object? value) {
    if (value == null) {
      return null;
    }
    if (value is DateTime) {
      return value;
    }
    if (value is! String || value.isEmpty) {
      return null;
    }
    return DateTime.tryParse(value);
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) {
      return const [];
    }
    return value
        .whereType<String>()
        .map((reminder) => reminder.trim())
        .where((reminder) => reminder.isNotEmpty)
        .toList();
  }

  static bool _boolValue(Object? value) {
    if (value is bool) {
      return value;
    }
    if (value is int) {
      return value == 1;
    }
    return false;
  }
}
