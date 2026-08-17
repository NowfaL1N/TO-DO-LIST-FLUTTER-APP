import 'package:flutter_test/flutter_test.dart';
import 'package:now_to_do/core/services/database_service.dart';
import 'package:now_to_do/data/models/app_settings_model.dart';
import 'package:now_to_do/data/models/task_model.dart';
import 'package:now_to_do/shared/enums/task_priority.dart';

void main() {
  setUpAll(() {
    DatabaseService.instance.isTestMode = true;
  });

  group('TaskPriority Extension Tests', () {
    test('Converts enum to string value correctly', () {
      expect(TaskPriority.imp.value, 'imp');
      expect(TaskPriority.notImp.value, 'notImp');
      expect(TaskPriority.needToComplete.value, 'needToComplete');
    });

    test('Displays correct UI labels', () {
      expect(TaskPriority.imp.label, 'IMP');
      expect(TaskPriority.notImp.label, 'NOT-IMP');
      expect(TaskPriority.needToComplete.label, 'NEED-TO-COMPLETE');
    });

    test('Parses enum from string correctly', () {
      expect(TaskPriorityExtension.fromString('imp'), TaskPriority.imp);
      expect(TaskPriorityExtension.fromString('notImp'), TaskPriority.notImp);
      expect(TaskPriorityExtension.fromString('needToComplete'), TaskPriority.needToComplete);
    });
  });

  group('TaskModel Serialization Tests', () {
    test('toMap and fromMap work symmetrically', () {
      final now = DateTime.now();
      final task = TaskModel(
        id: 1,
        title: 'Complete Step 2',
        description: 'Set up SQLite and models',
        taskDate: now,
        taskTime: '10:00 AM',
        priority: TaskPriority.imp,
        reminderEnabled: true,
        isCompleted: false,
        createdAt: now,
      );

      final map = task.toMap();
      final fromMapTask = TaskModel.fromMap(map);

      expect(fromMapTask.id, task.id);
      expect(fromMapTask.title, task.title);
      expect(fromMapTask.description, task.description);
      expect(fromMapTask.priority, TaskPriority.imp);
      expect(fromMapTask.reminderEnabled, true);
      expect(fromMapTask.isCompleted, false);
    });
  });

  group('AppSettingsModel Tests', () {
    test('Default values match requirements', () {
      const settings = AppSettingsModel();
      expect(settings.dayStartTime, '06:00');
      expect(settings.dayEndTime, '22:00');
      expect(settings.showOlderPendingTasks, false);
      expect(settings.profileName, null);
    });

    test('profileName persists through toMap and fromMap', () {
      const settings = AppSettingsModel(profileName: 'KUMBIDI');
      final map = settings.toMap();
      expect(map['profile_name'], 'KUMBIDI');

      final deserialized = AppSettingsModel.fromMap(map);
      expect(deserialized.profileName, 'KUMBIDI');
    });

    test('copyWith updates or clears profileName cleanly', () async {
      const initial = AppSettingsModel(profileName: 'KUMBIDI');
      final updated = initial.copyWith(profileName: 'Alex');
      expect(updated.profileName, 'Alex');

      final cleared = updated.copyWith(profileName: null);
      expect(cleared.profileName, null);
    });
  });

  group('DatabaseService Profile Settings Persistence Tests', () {
    test('updateSettings and getSettings persist profileName correctly', () async {
      final initial = await DatabaseService.instance.getSettings();
      final updated = initial.copyWith(profileName: 'KUMBIDI');

      await DatabaseService.instance.updateSettings(updated);

      final retrieved = await DatabaseService.instance.getSettings();
      expect(retrieved.profileName, 'KUMBIDI');
      expect(DatabaseService.instance.settingsNotifier.value.profileName, 'KUMBIDI');
    });
  });

  group('DatabaseService Date Filtering & Search Tests', () {
    test('getTasksBetweenDates filters correctly on web/in-memory store', () async {
      final aug15 = DateTime(2026, 8, 15);
      final aug20 = DateTime(2026, 8, 20);
      final sep1 = DateTime(2026, 9, 1);

      await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Aug 15 Task',
          taskDate: aug15,
          priority: TaskPriority.imp,
          createdAt: DateTime.now(),
        ),
      );

      await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Aug 20 Task',
          taskDate: aug20,
          priority: TaskPriority.needToComplete,
          createdAt: DateTime.now(),
        ),
      );

      await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Sep 1 Task',
          taskDate: sep1,
          priority: TaskPriority.notImp,
          createdAt: DateTime.now(),
        ),
      );

      final augustTasks = await DatabaseService.instance.getTasksBetweenDates(
        DateTime(2026, 8, 1),
        DateTime(2026, 8, 31),
      );

      expect(augustTasks.length, 2);
      expect(augustTasks.any((t) => t.title == 'Aug 15 Task'), true);
      expect(augustTasks.any((t) => t.title == 'Aug 20 Task'), true);
      expect(augustTasks.any((t) => t.title == 'Sep 1 Task'), false);
    });

    test('searchTasks performs case-insensitive search across title & description', () async {
      await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Submit Project Report',
          description: 'Quarterly review',
          taskDate: DateTime.now(),
          priority: TaskPriority.imp,
          createdAt: DateTime.now(),
        ),
      );

      final results = await DatabaseService.instance.searchTasks('report');
      expect(results.any((t) => t.title.contains('Report')), true);
    });

    test('getTaskById retrieves correct task by ID', () async {
      final id = await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Unique Task for ID lookup',
          taskDate: DateTime.now(),
          priority: TaskPriority.needToComplete,
          createdAt: DateTime.now(),
        ),
      );

      final fetched = await DatabaseService.instance.getTaskById(id);
      expect(fetched, isNotNull);
      expect(fetched!.title, 'Unique Task for ID lookup');

      final nonExistent = await DatabaseService.instance.getTaskById(999999);
      expect(nonExistent, isNull);
    });

    test('deleteTasks bulk deletes specified task IDs permanently', () async {
      final id1 = await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Bulk Task 1',
          taskDate: DateTime.now(),
          priority: TaskPriority.imp,
          createdAt: DateTime.now(),
        ),
      );
      final id2 = await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Bulk Task 2',
          taskDate: DateTime.now(),
          priority: TaskPriority.notImp,
          createdAt: DateTime.now(),
        ),
      );
      final id3 = await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Bulk Task 3',
          taskDate: DateTime.now(),
          priority: TaskPriority.needToComplete,
          createdAt: DateTime.now(),
        ),
      );

      final count = await DatabaseService.instance.deleteTasks([id1, id3]);
      expect(count, 2);

      expect(await DatabaseService.instance.getTaskById(id1), isNull);
      expect(await DatabaseService.instance.getTaskById(id2), isNotNull);
      expect(await DatabaseService.instance.getTaskById(id3), isNull);
    });

    test('toggleTaskCompletion updates isCompleted, completedAt, and triggers tasksChangeNotifier', () async {
      int notificationsTriggered = 0;
      void listener() {
        notificationsTriggered++;
      }

      DatabaseService.instance.tasksChangeNotifier.addListener(listener);

      final id = await DatabaseService.instance.insertTask(
        TaskModel(
          title: 'Sync Completion Test Task',
          taskDate: DateTime.now(),
          priority: TaskPriority.imp,
          isCompleted: false,
          createdAt: DateTime.now(),
        ),
      );

      final initialTask = await DatabaseService.instance.getTaskById(id);
      expect(initialTask!.isCompleted, false);
      expect(initialTask.completedAt, isNull);

      // Toggle to completed
      await DatabaseService.instance.toggleTaskCompletion(initialTask);
      final completedTask = await DatabaseService.instance.getTaskById(id);
      expect(completedTask!.isCompleted, true);
      expect(completedTask.completedAt, isNotNull);

      // Toggle back to pending
      await DatabaseService.instance.toggleTaskCompletion(completedTask);
      final pendingTask = await DatabaseService.instance.getTaskById(id);
      expect(pendingTask!.isCompleted, false);
      expect(pendingTask.completedAt, isNull);

      // Verify listener received notifications
      expect(notificationsTriggered > 0, true);

      DatabaseService.instance.tasksChangeNotifier.removeListener(listener);
    });
  });
}
