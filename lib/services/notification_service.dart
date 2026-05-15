import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../models/category_template.dart';
import '../models/stayon_item.dart';
import '../utils/item_status.dart';
import '../utils/reminder_utils.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static const int _maxNotificationsPerItem = 20;

  static Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    if (kIsWeb) {
      debugPrint('StayOn: Local notifications are not supported on web yet.');
      _initialized = true;
      return;
    }

    try {
      timezone_data.initializeTimeZones();

      const initializationSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
        macOS: DarwinInitializationSettings(),
      );

      await _notifications.initialize(settings: initializationSettings);

      _initialized = true;
    } catch (error) {
      debugPrint('StayOn: Notification initialization skipped. $error');
      _initialized = true;
    }
  }

  static Future<void> requestReminderPermissions() async {
    await initialize();

    if (kIsWeb) {
      return;
    }

    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();

    await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);

    await _notifications
        .resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  static Future<void> scheduleItemReminder(StayOnItem item) async {
    await initialize();

    final reminderDates = reminderDatesForItem(item);
    if (reminderDates.isEmpty) {
      return;
    }

    if (kIsWeb) {
      for (final reminderDate in reminderDates) {
        debugPrint(
          'StayOn: Reminder "${reminderDate.label}" for ${item.name} is ${formatStayOnDate(reminderDate.date!)}. Web notifications are not scheduled.',
        );
      }
      return;
    }

    for (var index = 0; index < reminderDates.length; index += 1) {
      final reminderDate = reminderDates[index];
      final date = reminderDate.date!;
      final scheduledDate = DateTime(date.year, date.month, date.day, 9);

      if (scheduledDate.isBefore(DateTime.now())) {
        debugPrint(
          'StayOn: Reminder "${reminderDate.label}" for ${item.name} is in the past; skipped.',
        );
        continue;
      }

      try {
        await _notifications.zonedSchedule(
          id: notificationIdForItemReminder(item.id, index),
          title: _notificationTitle(item),
          body: _notificationBody(item, reminderDate.label),
          scheduledDate: timezone.TZDateTime.from(
            scheduledDate,
            timezone.local,
          ),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'stayon_reminders',
              'StayOn reminders',
              channelDescription: 'Reminders for important StayOn dates',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
            iOS: DarwinNotificationDetails(),
            macOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: item.id,
        );
      } catch (error) {
        debugPrint('StayOn: Could not schedule notification. $error');
      }
    }
  }

  static Future<void> rescheduleItemReminder(StayOnItem item) async {
    await cancelItemReminder(item.id);
    await scheduleItemReminder(item);
  }

  static Future<void> cancelItemReminder(String itemId) async {
    await initialize();

    if (kIsWeb) {
      debugPrint('StayOn: Web notification cancel skipped for $itemId.');
      return;
    }

    try {
      await _notifications.cancel(id: notificationIdForItem(itemId));
      for (var index = 0; index < _maxNotificationsPerItem; index += 1) {
        await _notifications.cancel(
          id: notificationIdForItemReminder(itemId, index),
        );
      }
    } catch (error) {
      debugPrint('StayOn: Could not cancel notification. $error');
    }
  }

  static int notificationIdForItem(String itemId) {
    var hash = 0;
    for (final codeUnit in itemId.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  static int notificationIdForItemReminder(String itemId, int reminderIndex) {
    return notificationIdForItem('$itemId:$reminderIndex');
  }

  static String _notificationTitle(StayOnItem item) {
    if (item.name.trim().isEmpty) {
      return 'StayOn reminder';
    }

    final dateLabel = item.dateLabel?.toLowerCase() ?? 'is due';
    if (dateLabel.contains('expiry') || dateLabel.contains('expires')) {
      return '${item.name} expires soon';
    }
    if (dateLabel.contains('renewal') || dateLabel.contains('renews')) {
      return '${item.name} renews soon';
    }
    return '${item.name} is coming up';
  }

  static String _notificationBody(StayOnItem item, String reminderLabel) {
    final template = CategoryTemplates.forName(item.category);
    final dateLabel = item.dateLabel ?? template.dateFieldLabel;
    return 'Your ${template.name} item is due on ${formatStayOnDate(item.expiryDate)}. $dateLabel: ${formatStayOnDate(item.expiryDate)}. Reminder: $reminderLabel.';
  }
}
