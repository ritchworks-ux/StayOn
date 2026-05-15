import '../models/stayon_item.dart';

const String itemStatusExpired = 'expired';
const String itemStatusDueSoon = 'due_soon';
const String itemStatusUpcoming = 'upcoming';
const String itemStatusActive = 'active';
const String itemStatusArchived = 'archived';

enum StayOnItemStatus {
  done('Done'),
  archived('Archived'),
  overdue('Overdue'),
  today('Today'),
  dueSoon('Due Soon'),
  upcoming('Upcoming'),
  active('Active');

  const StayOnItemStatus(this.label);

  final String label;
}

DateTime dateOnly(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

String calculateItemStatus(StayOnItem item, {DateTime? now}) {
  if (item.archivedAt != null) {
    return itemStatusArchived;
  }

  final today = dateOnly(now ?? DateTime.now());
  final itemDate = dateOnly(item.date);

  if (itemDate.isBefore(today)) {
    return itemStatusExpired;
  }

  final dueSoonEndDate = today.add(const Duration(days: 30));
  if (!itemDate.isAfter(dueSoonEndDate)) {
    return itemStatusDueSoon;
  }

  return itemStatusUpcoming;
}

StayOnItemStatus statusForItem(StayOnItem item) {
  if (item.isDone) {
    return StayOnItemStatus.done;
  }

  final status = calculateItemStatus(item);
  switch (status) {
    case itemStatusArchived:
      return StayOnItemStatus.archived;
    case itemStatusExpired:
      return StayOnItemStatus.overdue;
    case itemStatusDueSoon:
      final today = dateOnly(DateTime.now());
      return dateOnly(item.date) == today
          ? StayOnItemStatus.today
          : StayOnItemStatus.dueSoon;
    case itemStatusUpcoming:
      return StayOnItemStatus.upcoming;
    default:
      return StayOnItemStatus.active;
  }
}

String formatStayOnDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}
