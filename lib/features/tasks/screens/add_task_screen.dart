import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/database_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../data/models/task_model.dart';
import '../../../shared/enums/task_priority.dart';
import '../../../shared/widgets/confirm_delete_dialog.dart';
import '../../../shared/widgets/priority_badge.dart';
import '../../../shared/widgets/soft_button.dart';
import '../../../shared/widgets/soft_card.dart';

class AddTaskScreen extends StatefulWidget {
  final TaskModel? taskToEdit;
  final DateTime? initialDate;

  const AddTaskScreen({
    super.key,
    this.taskToEdit,
    this.initialDate,
  });

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  late DateTime _selectedDate;
  TimeOfDay? _selectedTime;
  TaskPriority _selectedPriority = TaskPriority.needToComplete;
  bool _reminderEnabled = true;
  String? _validationError;

  bool get _isEditing => widget.taskToEdit != null;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? widget.taskToEdit?.taskDate ?? DateTime.now();

    if (widget.taskToEdit != null) {
      final task = widget.taskToEdit!;
      _titleController.text = task.title;
      _descriptionController.text = task.description ?? '';
      _selectedPriority = task.priority;
      _reminderEnabled = task.reminderEnabled;

      if (task.taskTime != null && task.taskTime!.isNotEmpty) {
        _selectedTime = _parseTimeOfDay(task.taskTime!);
      }
    }
  }

  TimeOfDay? _parseTimeOfDay(String timeStr) {
    try {
      final dt = DateFormat('hh:mm a').parse(timeStr);
      return TimeOfDay(hour: dt.hour, minute: dt.minute);
    } catch (_) {
      try {
        final parts = timeStr.split(':');
        return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      } catch (_) {
        return null;
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: AppColors.cardSurface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: AppColors.cardSurface,
              onSurface: AppColors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return 'Today (${DateFormat('MMM d').format(date)})';
    }
    return DateFormat('EEEE, MMM d, yyyy').format(date);
  }

  String _formatTime(TimeOfDay? time) {
    if (time == null) return 'No time set';
    final now = DateTime.now();
    final dt = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    return DateFormat('hh:mm a').format(dt);
  }

  Future<void> _saveTask() async {
    final title = _titleController.text.trim();

    if (title.isEmpty) {
      setState(() {
        _validationError = 'Please enter a task.';
      });
      return;
    }

    setState(() {
      _validationError = null;
    });

    final formattedTime = _selectedTime != null ? _formatTime(_selectedTime) : null;
    final description = _descriptionController.text.trim().isNotEmpty
        ? _descriptionController.text.trim()
        : null;

    if (_isEditing) {
      final updatedTask = widget.taskToEdit!.copyWith(
        title: title,
        description: description,
        taskDate: _selectedDate,
        taskTime: formattedTime,
        priority: _selectedPriority,
        reminderEnabled: _reminderEnabled,
      );
      await DatabaseService.instance.updateTask(updatedTask);
      await NotificationService.instance.rescheduleTaskReminder(updatedTask);
    } else {
      final newTask = TaskModel(
        title: title,
        description: description,
        taskDate: _selectedDate,
        taskTime: formattedTime,
        priority: _selectedPriority,
        reminderEnabled: _reminderEnabled,
        isCompleted: false,
        createdAt: DateTime.now(),
      );
      final insertedId = await DatabaseService.instance.insertTask(newTask);
      final taskWithId = newTask.copyWith(id: insertedId);
      await NotificationService.instance.scheduleTaskReminder(taskWithId);
    }

    await NotificationService.instance.scheduleDailySummaries();

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _confirmAndDeleteTask() async {
    if (!_isEditing || widget.taskToEdit?.id == null) return;

    final confirmed = await showConfirmDeleteDialog(context, count: 1);
    if (confirmed) {
      final taskId = widget.taskToEdit!.id!;
      await NotificationService.instance.cancelTaskReminder(taskId);
      await DatabaseService.instance.deleteTask(taskId);
      await NotificationService.instance.scheduleDailySummaries();

      if (mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Screen Header (Back Button, Title & Delete Action)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary, size: 20),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isEditing ? 'Edit Task' : 'Add Task',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  if (_isEditing)
                    IconButton(
                      onPressed: _confirmAndDeleteTask,
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.priorityImpText, size: 22),
                      tooltip: 'Delete Task',
                    ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Task Title Input Section
                    const Text(
                      'TASK TITLE',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SoftCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      border: _validationError != null
                          ? Border.all(color: AppColors.priorityImpText, width: 1.5)
                          : null,
                      child: TextField(
                        controller: _titleController,
                        onChanged: (_) {
                          if (_validationError != null) {
                            setState(() => _validationError = null);
                          }
                        },
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: const InputDecoration(
                          hintText: "What's on your mind?",
                          hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 16, fontWeight: FontWeight.normal),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    if (_validationError != null) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Text(
                          _validationError!,
                          style: const TextStyle(
                            color: AppColors.priorityImpText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),

                    // Description Input Section
                    const Text(
                      'DESCRIPTION',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SoftCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: TextField(
                        controller: _descriptionController,
                        maxLines: 3,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Add some details...',
                          hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Date & Time Selectors Row
                    Row(
                      children: [
                        // Date Selector Card
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'DATE',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SoftCard(
                                onTap: _pickDate,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_month_outlined, color: AppColors.primary, size: 20),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _formatDate(_selectedDate),
                                        style: const TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Time Selector Card
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'TIME',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SoftCard(
                                onTap: _pickTime,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time_rounded, color: AppColors.primary, size: 20),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _formatTime(_selectedTime),
                                        style: TextStyle(
                                          color: _selectedTime != null ? AppColors.textPrimary : AppColors.textMuted,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (_selectedTime != null)
                                      GestureDetector(
                                        onTap: () => setState(() => _selectedTime = null),
                                        child: const Icon(Icons.close, size: 16, color: AppColors.textMuted),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Priority Selector Section
                    const Text(
                      'PRIORITY',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: TaskPriority.values.map((priority) {
                        final isSelected = _selectedPriority == priority;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4.0),
                            child: SoftCard(
                              onTap: () => setState(() => _selectedPriority = priority),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              border: isSelected
                                  ? Border.all(color: AppColors.primary, width: 2)
                                  : null,
                              backgroundColor: isSelected
                                  // ignore: deprecated_member_use
                                  ? AppColors.primaryContainer.withOpacity(0.8)
                                  : AppColors.cardSurface,
                              child: Center(
                                child: PriorityBadge(priority: priority),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),

                    // Reminder Switch Section
                    SoftCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.notifications_active_outlined, color: AppColors.primary, size: 22),
                              SizedBox(width: 12),
                              Text(
                                'Remind me',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          Switch(
                            value: _reminderEnabled,
                            onChanged: (val) => setState(() => _reminderEnabled = val),
                            activeThumbColor: AppColors.primary,
                            activeTrackColor: AppColors.primaryContainer,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Submit Button: "Create Task" or "Update Task"
                    SizedBox(
                      width: double.infinity,
                      child: SoftButton(
                        onPressed: _saveTask,
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: Text(
                            _isEditing ? 'Update Task' : 'Create Task',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
