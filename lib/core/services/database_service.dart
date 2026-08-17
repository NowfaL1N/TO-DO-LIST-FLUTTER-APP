import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../../data/models/app_settings_model.dart';
import '../../data/models/task_model.dart';
import 'notification_service.dart';

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();
  static Database? _database;

  bool isTestMode = false;

  final ValueNotifier<AppSettingsModel> settingsNotifier = ValueNotifier(const AppSettingsModel());
  final ValueNotifier<int> tasksChangeNotifier = ValueNotifier<int>(0);

  // In-memory fallback storage for Web platform & Test environment
  final List<TaskModel> _webTasks = [];
  AppSettingsModel _webSettings = const AppSettingsModel();
  int _webIdCounter = 1;

  DatabaseService._internal();

  bool get _useInMemory => kIsWeb || isTestMode;

  void notifyTasksChanged() {
    tasksChangeNotifier.value++;
  }

  Future<void> init() async {
    if (!_useInMemory) {
      await database;
    }
    await getSettings();
  }

  Future<Database?> get database async {
    if (_useInMemory) return null;
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, 'now_to_do.db');

    return await openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT,
        task_date TEXT NOT NULL,
        task_time TEXT,
        priority TEXT NOT NULL,
        reminder_enabled INTEGER NOT NULL DEFAULT 1,
        is_completed INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        completed_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        id INTEGER PRIMARY KEY,
        day_start_time TEXT NOT NULL DEFAULT '06:00',
        day_end_time TEXT NOT NULL DEFAULT '22:00',
        show_older_pending_tasks INTEGER NOT NULL DEFAULT 0,
        profile_name TEXT,
        profile_image_path TEXT
      )
    ''');

    await db.insert('settings', {
      'id': 1,
      'day_start_time': '06:00',
      'day_end_time': '22:00',
      'show_older_pending_tasks': 0,
    });
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE settings ADD COLUMN profile_name TEXT;');
      await db.execute('ALTER TABLE settings ADD COLUMN profile_image_path TEXT;');
    }
  }

  // --- TASK CRUD OPERATIONS ---

  Future<int> insertTask(TaskModel task) async {
    int newId;
    if (_useInMemory) {
      newId = _webIdCounter++;
      final taskWithId = task.copyWith(id: newId);
      _webTasks.add(taskWithId);
    } else {
      final db = await database;
      newId = await db!.insert('tasks', task.toMap());
    }
    notifyTasksChanged();
    return newId;
  }

  Future<List<TaskModel>> getAllTasks() async {
    if (_useInMemory) {
      return List.unmodifiable(_webTasks);
    }
    final db = await database;
    final List<Map<String, dynamic>> maps = await db!.query('tasks', orderBy: 'task_date ASC');
    return maps.map((map) => TaskModel.fromMap(map)).toList();
  }

  Future<TaskModel?> getTaskById(int id) async {
    if (_useInMemory) {
      final matches = _webTasks.where((t) => t.id == id);
      return matches.isNotEmpty ? matches.first : null;
    }
    final db = await database;
    final List<Map<String, dynamic>> maps = await db!.query(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return TaskModel.fromMap(maps.first);
    }
    return null;
  }

  Future<List<TaskModel>> getTasksByDate(DateTime date) async {
    if (_useInMemory) {
      return _webTasks
          .where((task) =>
              task.taskDate.year == date.year &&
              task.taskDate.month == date.month &&
              task.taskDate.day == date.day)
          .toList();
    }
    final db = await database;
    final List<Map<String, dynamic>> maps = await db!.query('tasks');
    
    // Match calendar date strictly by year, month, and day
    return maps
        .map((map) => TaskModel.fromMap(map))
        .where((task) =>
            task.taskDate.year == date.year &&
            task.taskDate.month == date.month &&
            task.taskDate.day == date.day)
        .toList();
  }

  Future<List<TaskModel>> getTasksBetweenDates(DateTime startDate, DateTime endDate) async {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);

    if (_useInMemory) {
      return _webTasks.where((task) {
        return (task.taskDate.isAfter(start) || task.taskDate.isAtSameMomentAs(start)) &&
            (task.taskDate.isBefore(end) || task.taskDate.isAtSameMomentAs(end));
      }).toList();
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db!.query('tasks');
    return maps
        .map((map) => TaskModel.fromMap(map))
        .where((task) =>
            (task.taskDate.isAfter(start) || task.taskDate.isAtSameMomentAs(start)) &&
            (task.taskDate.isBefore(end) || task.taskDate.isAtSameMomentAs(end)))
        .toList();
  }

  Future<List<TaskModel>> getPendingTasksBeforeDate(DateTime date) async {
    final target = DateTime(date.year, date.month, date.day);

    if (_useInMemory) {
      return _webTasks
          .where((task) => !task.isCompleted && task.taskDate.isBefore(target))
          .toList();
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db!.query('tasks');
    return maps
        .map((map) => TaskModel.fromMap(map))
        .where((task) => !task.isCompleted && task.taskDate.isBefore(target))
        .toList();
  }

  Future<List<TaskModel>> searchTasks(String query) async {
    final cleanQuery = query.trim().toLowerCase();
    if (cleanQuery.isEmpty) return getAllTasks();

    if (_useInMemory) {
      return _webTasks.where((task) {
        final titleMatch = task.title.toLowerCase().contains(cleanQuery);
        final descMatch = task.description != null && task.description!.toLowerCase().contains(cleanQuery);
        return titleMatch || descMatch;
      }).toList();
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db!.query(
      'tasks',
      where: 'title LIKE ? OR description LIKE ?',
      whereArgs: ['%$cleanQuery%', '%$cleanQuery%'],
      orderBy: 'task_date DESC',
    );
    return maps.map((map) => TaskModel.fromMap(map)).toList();
  }

  Future<int> updateTask(TaskModel task) async {
    int result = 0;
    if (_useInMemory) {
      final index = _webTasks.indexWhere((t) => t.id == task.id);
      if (index != -1) {
        _webTasks[index] = task;
        result = 1;
      }
    } else {
      final db = await database;
      if (task.id != null) {
        result = await db!.update(
          'tasks',
          task.toMap(),
          where: 'id = ?',
          whereArgs: [task.id],
        );
      }
    }
    if (result > 0) {
      notifyTasksChanged();
    }
    return result;
  }

  Future<int> deleteTask(int id) async {
    int result = 0;
    if (_useInMemory) {
      final initialLength = _webTasks.length;
      _webTasks.removeWhere((t) => t.id == id);
      result = initialLength - _webTasks.length;
    } else {
      final db = await database;
      result = await db!.delete(
        'tasks',
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    if (result > 0) {
      notifyTasksChanged();
    }
    return result;
  }

  Future<int> deleteTasks(List<int> ids) async {
    if (ids.isEmpty) return 0;
    int result = 0;
    if (_useInMemory) {
      final initialLength = _webTasks.length;
      _webTasks.removeWhere((t) => t.id != null && ids.contains(t.id));
      result = initialLength - _webTasks.length;
    } else {
      final db = await database;
      final placeholders = List.filled(ids.length, '?').join(',');
      result = await db!.delete(
        'tasks',
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
    }
    if (result > 0) {
      notifyTasksChanged();
    }
    return result;
  }

  // --- CENTRALIZED TASK MUTATION HELPERS ---

  Future<void> toggleTaskCompletion(TaskModel task) async {
    if (task.id == null) return;
    final isNowCompleted = !task.isCompleted;
    final updatedTask = task.copyWith(
      isCompleted: isNowCompleted,
      completedAt: isNowCompleted ? DateTime.now() : null,
      clearCompletedAt: !isNowCompleted,
    );
    await updateTask(updatedTask);

    if (isNowCompleted) {
      await NotificationService.instance.cancelTaskReminder(task.id!);
    } else {
      await NotificationService.instance.scheduleTaskReminder(updatedTask);
    }

    await NotificationService.instance.scheduleDailySummaries();
  }

  Future<void> deleteTaskAndNotification(int id) async {
    await NotificationService.instance.cancelTaskReminder(id);
    await deleteTask(id);
    await NotificationService.instance.scheduleDailySummaries();
  }

  Future<void> deleteTasksAndNotifications(List<int> ids) async {
    for (final id in ids) {
      await NotificationService.instance.cancelTaskReminder(id);
    }
    await deleteTasks(ids);
    await NotificationService.instance.scheduleDailySummaries();
  }

  // --- SETTINGS OPERATIONS ---

  Future<AppSettingsModel> getSettings() async {
    if (_useInMemory) {
      settingsNotifier.value = _webSettings;
      return _webSettings;
    }
    final db = await database;
    final List<Map<String, dynamic>> maps = await db!.query('settings', where: 'id = ?', whereArgs: [1]);
    if (maps.isNotEmpty) {
      final settings = AppSettingsModel.fromMap(maps.first);
      settingsNotifier.value = settings;
      return settings;
    }
    const defaultSettings = AppSettingsModel();
    settingsNotifier.value = defaultSettings;
    return defaultSettings;
  }

  Future<int> updateSettings(AppSettingsModel settings) async {
    _webSettings = settings;
    settingsNotifier.value = settings;

    if (_useInMemory) {
      return 1;
    }
    final db = await database;
    final count = await db!.update(
      'settings',
      settings.toMap(),
      where: 'id = ?',
      whereArgs: [1],
    );
    if (count == 0) {
      await db.insert('settings', settings.toMap());
      return 1;
    }
    return count;
  }
}
