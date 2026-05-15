import 'package:intl/intl.dart';

DateTime stayOnDateOnly(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

String formatFriendlyDate(DateTime date) {
  return DateFormat('MMM d, yyyy').format(date);
}

int daysUntil(DateTime date, {DateTime? from}) {
  final start = stayOnDateOnly(from ?? DateTime.now());
  final end = stayOnDateOnly(date);
  return end.difference(start).inDays;
}
