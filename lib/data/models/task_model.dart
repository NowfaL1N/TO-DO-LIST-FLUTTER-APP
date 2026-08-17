import '../../shared/enums/task_priority.dart';

class TaskModel {
  final int? id;
  final String title;
  final String? description;
  final DateTime taskDate;
  final String? taskTime;
  final TaskPriority priority;
  final bool reminderEnabled;
  final bool isCompleted;
  final DateTime createdAt;
  final DateTime? completedAt;

  const TaskModel({
    this.id,
    required this.title,
    this.description,
    required this.taskDate,
    this.taskTime,
    required this.priority,
    this.reminderEnabled = true,
    this.isCompleted = false,
    required this.createdAt,
    this.completedAt,
  });

  TaskModel copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? taskDate,
    String? taskTime,
    TaskPriority? priority,
    bool? reminderEnabled,
    bool? isCompleted,
    DateTime? createdAt,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    return TaskModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      taskDate: taskDate ?? this.taskDate,
      taskTime: taskTime ?? this.taskTime,
      priority: priority ?? this.priority,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'description': description,
      'task_date': taskDate.toIso8601String(),
      'task_time': taskTime,
      'priority': priority.value,
      'reminder_enabled': reminderEnabled ? 1 : 0,
      'is_completed': isCompleted ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
      'completed_at': completedAt?.toIso8601String(),
    };
  }

  factory TaskModel.fromMap(Map<String, dynamic> map) {
    return TaskModel(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String?,
      taskDate: DateTime.parse(map['task_date'] as String),
      taskTime: map['task_time'] as String?,
      priority: TaskPriorityExtension.fromString(map['priority'] as String),
      reminderEnabled: (map['reminder_enabled'] as int) == 1,
      isCompleted: (map['is_completed'] as int) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      completedAt: map['completed_at'] != null ? DateTime.parse(map['completed_at'] as String) : null,
    );
  }
}
