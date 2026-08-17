import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../../data/models/task_model.dart';
import '../../features/tasks/screens/add_task_screen.dart';
import 'database_service.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static const int morningSummaryNotificationId = 88888;
  static const int endOfDaySummaryNotificationId = 99999;

  final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  NotificationService._internal();

  Future<void> initialize() async {
    if (kIsWeb || _isInitialized) return;

    try {
      tz.initializeTimeZones();

      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _notificationsPlugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _onNotificationTap,
      );

      // Create Android Notification Channel
      const androidChannel = AndroidNotificationChannel(
        'task_reminders_channel',
        'Task Reminders',
        description: 'Notifications for scheduled Now-To-Do tasks',
        importance: Importance.high,
      );

      await _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(androidChannel);

      _isInitialized = true;
    } catch (e) {
      debugPrint('NotificationService initialization note: $e');
    }
  }

  void _onNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload != null && payload.isNotEmpty) {
      final taskId = int.tryParse(payload);
      if (taskId != null && taskId != morningSummaryNotificationId && taskId != endOfDaySummaryNotificationId) {
        _navigateToTask(taskId);
      }
    }
  }

  Future<void> checkAppLaunchNotification() async {
    if (kIsWeb) return;
    try {
      final details = await _notificationsPlugin.getNotificationAppLaunchDetails();
      if (details != null && details.didNotificationLaunchApp && details.notificationResponse != null) {
        final payload = details.notificationResponse!.payload;
        if (payload != null && payload.isNotEmpty) {
          final taskId = int.tryParse(payload);
          if (taskId != null && taskId != morningSummaryNotificationId && taskId != endOfDaySummaryNotificationId) {
            _navigateToTask(taskId);
          }
        }
      }
    } catch (e) {
      debugPrint('Error checking launch notification: $e');
    }
  }

  Future<void> _navigateToTask(int taskId) async {
    try {
      final task = await DatabaseService.instance.getTaskById(taskId);
      if (task != null && navigatorKey.currentState != null) {
        navigatorKey.currentState!.push(
          MaterialPageRoute(builder: (context) => AddTaskScreen(taskToEdit: task)),
        );
      }
    } catch (e) {
      debugPrint('Error navigating to task from notification: $e');
    }
  }

  Future<void> requestPermissions() async {
    if (kIsWeb) return;
    try {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestNotificationsPermission();
        await androidPlugin.requestExactAlarmsPermission();
      }

      final iosPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosPlugin != null) {
        await iosPlugin.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (e) {
      debugPrint('Notification permission request note: $e');
    }
  }

  DateTime? _getScheduledDateTime(TaskModel task) {
    if (!task.reminderEnabled || task.taskTime == null || task.taskTime!.isEmpty || task.isCompleted) {
      return null;
    }

    try {
      int hour = 0;
      int minute = 0;

      try {
        final parsed = DateFormat('hh:mm a').parse(task.taskTime!);
        hour = parsed.hour;
        minute = parsed.minute;
      } catch (_) {
        final parts = task.taskTime!.split(':');
        hour = int.parse(parts[0]);
        minute = int.parse(parts[1]);
      }

      final scheduledDateTime = DateTime(
        task.taskDate.year,
        task.taskDate.month,
        task.taskDate.day,
        hour,
        minute,
      );

      // Only schedule if the date/time is in the future
      if (scheduledDateTime.isBefore(DateTime.now())) {
        return null;
      }

      return scheduledDateTime;
    } catch (_) {
      return null;
    }
  }

  Future<void> scheduleTaskReminder(TaskModel task) async {
    if (kIsWeb || task.id == null) return;

    final scheduledDateTime = _getScheduledDateTime(task);
    if (scheduledDateTime == null) {
      await cancelTaskReminder(task.id!);
      return;
    }

    try {
      final tzScheduledDateTime = tz.TZDateTime.from(scheduledDateTime, tz.local);

      const androidDetails = AndroidNotificationDetails(
        'task_reminders_channel',
        'Task Reminders',
        channelDescription: 'Notifications for scheduled Now-To-Do tasks',
        importance: Importance.high,
        priority: Priority.high,
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      await _notificationsPlugin.zonedSchedule(
        id: task.id!,
        title: 'Now-To-Do',
        body: 'Time for: ${task.title}',
        scheduledDate: tzScheduledDateTime,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: task.id.toString(),
      );
    } catch (e) {
      debugPrint('Schedule task reminder note: $e');
    }
  }

  Future<void> cancelTaskReminder(int taskId) async {
    if (kIsWeb) return;
    try {
      await _notificationsPlugin.cancel(id: taskId);
    } catch (e) {
      debugPrint('Cancel task reminder note: $e');
    }
  }

  Future<void> rescheduleTaskReminder(TaskModel task) async {
    if (task.id != null) {
      await cancelTaskReminder(task.id!);
      await scheduleTaskReminder(task);
    }
  }

  // --- DAILY SUMMARY NOTIFICATIONS ---

  Future<void> cancelDailySummaries() async {
    if (kIsWeb) return;
    await cancelTaskReminder(morningSummaryNotificationId);
    await cancelTaskReminder(endOfDaySummaryNotificationId);
  }

  Future<void> scheduleDailySummaries() async {
    if (kIsWeb) return;

    try {
      final settings = await DatabaseService.instance.getSettings();
      final now = DateTime.now();

      // Today & Yesterday task queries
      final todayTasks = await DatabaseService.instance.getTasksByDate(now);
      final yesterday = now.subtract(const Duration(days: 1));
      final yesterdayTasks = await DatabaseService.instance.getTasksByDate(yesterday);

      // Morning summary calculations
      final todayTaskCount = todayTasks.length;
      final yesterdayPendingCount = yesterdayTasks.where((t) => !t.isCompleted).length;

      final morningTitle = (settings.profileName != null && settings.profileName!.isNotEmpty)
          ? 'Good morning, ${settings.profileName} ☀️'
          : 'Good morning ☀️';

      String morningBody;
      if (todayTaskCount == 0 && yesterdayPendingCount == 0) {
        morningBody = 'Nothing planned today • You\'re all caught up 🎉';
      } else if (todayTaskCount == 0) {
        morningBody = 'Nothing planned today • $yesterdayPendingCount pending from yesterday';
      } else if (yesterdayPendingCount == 0) {
        morningBody = '$todayTaskCount task${todayTaskCount > 1 ? 's' : ''} today • Yesterday is clear';
      } else {
        morningBody = '$todayTaskCount task${todayTaskCount > 1 ? 's' : ''} today • $yesterdayPendingCount pending from yesterday';
      }

      // End of day summary calculations
      final completedTodayCount = todayTasks
          .where((t) =>
              t.isCompleted &&
              t.completedAt != null &&
              t.completedAt!.year == now.year &&
              t.completedAt!.month == now.month &&
              t.completedAt!.day == now.day)
          .length;
      final pendingTodayCount = todayTasks.where((t) => !t.isCompleted).length;

      String endOfDayBody;
      if (todayTaskCount == 0) {
        endOfDayBody = 'Nothing was scheduled today.';
      } else if (pendingTodayCount == 0) {
        endOfDayBody = 'Completed $completedTodayCount • All done 🎉';
      } else {
        endOfDayBody = 'Completed $completedTodayCount • $pendingTodayCount task${pendingTodayCount > 1 ? 's' : ''} still pending';
      }

      const androidDetails = AndroidNotificationDetails(
        'task_reminders_channel',
        'Task Reminders',
        channelDescription: 'Notifications for scheduled Now-To-Do tasks',
        importance: Importance.high,
        priority: Priority.high,
      );

      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );

      // Parse Morning Time
      final morningParts = settings.dayStartTime.split(':');
      final morningHour = int.parse(morningParts[0]);
      final morningMinute = int.parse(morningParts[1]);

      final nowTz = tz.TZDateTime.now(tz.local);
      var morningScheduled = tz.TZDateTime(
        tz.local,
        nowTz.year,
        nowTz.month,
        nowTz.day,
        morningHour,
        morningMinute,
      );
      if (morningScheduled.isBefore(nowTz)) {
        morningScheduled = morningScheduled.add(const Duration(days: 1));
      }

      await _notificationsPlugin.zonedSchedule(
        id: morningSummaryNotificationId,
        title: morningTitle,
        body: morningBody,
        scheduledDate: morningScheduled,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );

      // Parse End-of-Day Time
      final endParts = settings.dayEndTime.split(':');
      final endHour = int.parse(endParts[0]);
      final endMinute = int.parse(endParts[1]);

      var endScheduled = tz.TZDateTime(
        tz.local,
        nowTz.year,
        nowTz.month,
        nowTz.day,
        endHour,
        endMinute,
      );
      if (endScheduled.isBefore(nowTz)) {
        endScheduled = endScheduled.add(const Duration(days: 1));
      }

      await _notificationsPlugin.zonedSchedule(
        id: endOfDaySummaryNotificationId,
        title: 'Daily Summary',
        body: endOfDayBody,
        scheduledDate: endScheduled,
        notificationDetails: notificationDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint('Schedule daily summaries note: $e');
    }
  }
}
