import '../models/stayon_item.dart';
import 'item_status.dart';

class ReminderScheduleResult {
  const ReminderScheduleResult({
    required this.scheduled,
    required this.skipped,
  });

  final List<StayOnReminderDate> scheduled;
  final List<SkippedReminderDate> skipped;
}

class SkippedReminderDate {
  const SkippedReminderDate({
    required this.offsetDays,
    required this.date,
    required this.reason,
  });

  final int offsetDays;
  final DateTime date;
  final String reason;
}

ReminderScheduleResult reminderScheduleForItem(
  StayOnItem item, {
  DateTime? now,
}) {
  final today = dateOnly(now ?? DateTime.now());
  final scheduled = <StayOnReminderDate>[];
  final skipped = <SkippedReminderDate>[];

  for (final offset in item.reminderOffsets.toSet()) {
    final reminderDate = dateOnly(item.date).subtract(Duration(days: offset));
    if (reminderDate.isBefore(today)) {
      skipped.add(
        SkippedReminderDate(
          offsetDays: offset,
          date: reminderDate,
          reason: 'Reminder date is in the past.',
        ),
      );
      continue;
    }

    scheduled.add(
      StayOnReminderDate(
        label: labelForReminderOffset(offset),
        date: reminderDate,
      ),
    );
  }

  scheduled.sort((a, b) => a.date!.compareTo(b.date!));
  return ReminderScheduleResult(scheduled: scheduled, skipped: skipped);
}

DateTime? reminderDateForItem(StayOnItem? item) {
  if (item == null || item.isDone) {
    return null;
  }

  final dates = reminderDatesForItem(item);
  return dates.isEmpty ? null : dates.first.date;
}

List<StayOnReminderDate> reminderDatesForItem(StayOnItem? item) {
  if (item == null || item.isDone) {
    return const [];
  }

  if (item.reminderOffsets.isNotEmpty) {
    return reminderScheduleForItem(item).scheduled;
  }

  return item.reminderList
      .map(
        (reminder) => StayOnReminderDate(
          label: reminder,
          date: calculateReminderDate(item.expiryDate, reminder),
        ),
      )
      .where((reminderDate) => reminderDate.date != null)
      .map(
        (reminderDate) => StayOnReminderDate(
          label: reminderDate.label,
          date: reminderDate.date!,
        ),
      )
      .toList();
}

String reminderSummaryForItem(StayOnItem item) {
  final reminders = item.reminderList;
  if (reminders.isEmpty) {
    return 'No reminders set';
  }

  if (reminders.length == 1) {
    return reminders.first;
  }

  if (reminders.length <= 3) {
    return reminders.join(', ');
  }

  return '${reminders.length} reminders set';
}

String labelForReminderOffset(int offsetDays) {
  if (offsetDays == 0) {
    return 'On the day';
  }
  if (offsetDays == 1) {
    return '1 day before';
  }
  return '$offsetDays days before';
}

DateTime? calculateReminderDate(DateTime? importantDate, String? reminder) {
  if (importantDate == null) {
    return null;
  }

  final normalizedReminder = (reminder ?? '').trim().toLowerCase();
  final importantDateOnly = DateTime(
    importantDate.year,
    importantDate.month,
    importantDate.day,
  );

  if (normalizedReminder.isEmpty || normalizedReminder == 'on the day') {
    return importantDateOnly;
  }

  final dayMatch = RegExp(
    r'^(\d+)\s+day[s]?\s+before$',
  ).firstMatch(normalizedReminder);
  if (dayMatch != null) {
    final days = int.tryParse(dayMatch.group(1)!);
    if (days == null) {
      return importantDateOnly;
    }
    return importantDateOnly.subtract(Duration(days: days));
  }

  final weekMatch = RegExp(
    r'^(\d+)\s+week[s]?\s+before$',
  ).firstMatch(normalizedReminder);
  if (weekMatch != null) {
    final weeks = int.tryParse(weekMatch.group(1)!);
    if (weeks == null) {
      return importantDateOnly;
    }
    return importantDateOnly.subtract(Duration(days: weeks * 7));
  }

  final monthMatch = RegExp(
    r'^(\d+)\s+month[s]?\s+before$',
  ).firstMatch(normalizedReminder);
  if (monthMatch != null) {
    final months = int.tryParse(monthMatch.group(1)!);
    if (months == null) {
      return importantDateOnly;
    }
    return _subtractMonths(importantDateOnly, months);
  }

  return importantDateOnly;
}

DateTime _subtractMonths(DateTime date, int months) {
  final targetMonthIndex = date.month - months;
  final targetYear = date.year + ((targetMonthIndex - 1) ~/ 12);
  final targetMonth = ((targetMonthIndex - 1) % 12) + 1;
  final targetDay = _clampDay(date.day, targetYear, targetMonth);
  return DateTime(targetYear, targetMonth, targetDay);
}

int _clampDay(int day, int year, int month) {
  final lastDayOfMonth = DateTime(year, month + 1, 0).day;
  if (day > lastDayOfMonth) {
    return lastDayOfMonth;
  }
  return day;
}

class StayOnReminderDate {
  const StayOnReminderDate({required this.label, required this.date});

  final String label;
  final DateTime? date;
}
