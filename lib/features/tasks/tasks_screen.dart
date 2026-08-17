import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/database_service.dart';
import '../../data/models/task_model.dart';
import '../../shared/widgets/confirm_delete_dialog.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/priority_badge.dart';
import '../../shared/widgets/quick_add_bar.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../../shared/widgets/soft_text_field.dart';
import 'screens/add_task_screen.dart';

enum _TaskFilter { all, pending, completed }

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final _searchController = TextEditingController();
  _TaskFilter _selectedFilter = _TaskFilter.all;
  List<TaskModel> _allTasks = [];
  bool _isLoading = true;

  // Multi-select state
  bool _isSelectionMode = false;
  final Set<int> _selectedTaskIds = {};

  @override
  void initState() {
    super.initState();
    _loadTasks();
    DatabaseService.instance.tasksChangeNotifier.addListener(_onTasksChanged);
  }

  @override
  void dispose() {
    DatabaseService.instance.tasksChangeNotifier.removeListener(_onTasksChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onTasksChanged() {
    if (mounted) {
      _loadTasks();
    }
  }

  Future<void> _loadTasks() async {
    setState(() => _isLoading = true);

    final query = _searchController.text.trim();
    List<TaskModel> tasks;
    if (query.isNotEmpty) {
      tasks = await DatabaseService.instance.searchTasks(query);
    } else {
      tasks = await DatabaseService.instance.getAllTasks();
    }

    if (mounted) {
      setState(() {
        _allTasks = tasks;
        // Remove any selected IDs that no longer exist
        final existingIds = tasks.map((t) => t.id).whereType<int>().toSet();
        _selectedTaskIds.removeWhere((id) => !existingIds.contains(id));
        if (_selectedTaskIds.isEmpty) {
          _isSelectionMode = false;
        }
        _isLoading = false;
      });
    }
  }

  void _toggleSelectionMode({int? initialTaskId}) {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedTaskIds.clear();
      if (_isSelectionMode && initialTaskId != null) {
        _selectedTaskIds.add(initialTaskId);
      }
    });
  }

  void _toggleTaskSelection(int taskId) {
    setState(() {
      if (_selectedTaskIds.contains(taskId)) {
        _selectedTaskIds.remove(taskId);
        if (_selectedTaskIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedTaskIds.add(taskId);
      }
    });
  }

  void _toggleSelectAll(List<TaskModel> currentVisibleTasks) {
    final validIds = currentVisibleTasks.map((t) => t.id).whereType<int>().toSet();
    if (validIds.isEmpty) return;

    setState(() {
      if (_selectedTaskIds.containsAll(validIds)) {
        _selectedTaskIds.removeAll(validIds);
        if (_selectedTaskIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedTaskIds.addAll(validIds);
        _isSelectionMode = true;
      }
    });
  }

  Future<void> _deleteSelectedTasks() async {
    if (_selectedTaskIds.isEmpty) return;

    final count = _selectedTaskIds.length;
    final confirmed = await showConfirmDeleteDialog(context, count: count);

    if (confirmed) {
      final idsToDelete = _selectedTaskIds.toList();
      setState(() {
        _selectedTaskIds.clear();
        _isSelectionMode = false;
      });
      await DatabaseService.instance.deleteTasksAndNotifications(idsToDelete);
    }
  }

  Future<void> _toggleTaskStatus(TaskModel task) async {
    await DatabaseService.instance.toggleTaskCompletion(task);
  }

  Future<void> _openEditTask(TaskModel task) async {
    final result = await Navigator.push<bool>(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            AddTaskScreen(taskToEdit: task),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
      ),
    );

    if (result == true) _loadTasks();
  }

  Future<void> _openAddTaskScreen() async {
    final result = await Navigator.push<bool>(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const AddTaskScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.05),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
      ),
    );

    if (result == true) _loadTasks();
  }

  int _parseTimeToMinutes(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return 9999;
    try {
      final parsed = DateFormat('hh:mm a').parse(timeStr);
      return parsed.hour * 60 + parsed.minute;
    } catch (_) {
      try {
        final parts = timeStr.split(':');
        return int.parse(parts[0]) * 60 + int.parse(parts[1]);
      } catch (_) {
        return 9999;
      }
    }
  }

  // Categorize tasks into sections
  Map<String, List<TaskModel>> _categorizeTasks(List<TaskModel> tasks) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final overdue = <TaskModel>[];
    final todayTasks = <TaskModel>[];
    final upcoming = <TaskModel>[];
    final completed = <TaskModel>[];

    for (final task in tasks) {
      final taskDay = DateTime(task.taskDate.year, task.taskDate.month, task.taskDate.day);

      if (task.isCompleted) {
        completed.add(task);
      } else if (taskDay.isBefore(today)) {
        overdue.add(task);
      } else if (taskDay.isAtSameMomentAs(today)) {
        todayTasks.add(task);
      } else {
        upcoming.add(task);
      }
    }

    // Sort each section
    overdue.sort((a, b) => a.taskDate.compareTo(b.taskDate));

    todayTasks.sort((a, b) {
      final aMin = _parseTimeToMinutes(a.taskTime);
      final bMin = _parseTimeToMinutes(b.taskTime);
      return aMin.compareTo(bMin);
    });

    upcoming.sort((a, b) {
      final dateCmp = a.taskDate.compareTo(b.taskDate);
      if (dateCmp != 0) return dateCmp;
      return _parseTimeToMinutes(a.taskTime).compareTo(_parseTimeToMinutes(b.taskTime));
    });

    completed.sort((a, b) => b.taskDate.compareTo(a.taskDate));

    return {
      if (overdue.isNotEmpty) 'Overdue': overdue,
      if (todayTasks.isNotEmpty) 'Today': todayTasks,
      if (upcoming.isNotEmpty) 'Upcoming': upcoming,
      if (completed.isNotEmpty) 'Completed': completed,
    };
  }

  List<TaskModel> _applyFilter(List<TaskModel> tasks) {
    switch (_selectedFilter) {
      case _TaskFilter.pending:
        return tasks.where((t) => !t.isCompleted).toList();
      case _TaskFilter.completed:
        return tasks.where((t) => t.isCompleted).toList();
      case _TaskFilter.all:
        return tasks;
    }
  }

  String _formatTaskDate(TaskModel task) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final taskDay = DateTime(task.taskDate.year, task.taskDate.month, task.taskDate.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final tomorrow = today.add(const Duration(days: 1));

    if (taskDay.isAtSameMomentAs(today)) return 'Today';
    if (taskDay.isAtSameMomentAs(yesterday)) return 'Yesterday';
    if (taskDay.isAtSameMomentAs(tomorrow)) return 'Tomorrow';
    return DateFormat('MMM d').format(task.taskDate);
  }

  @override
  Widget build(BuildContext context) {
    final filteredTasks = _applyFilter(_allTasks);
    final visibleIds = filteredTasks.map((t) => t.id).whereType<int>().toSet();
    final isAllVisibleSelected = visibleIds.isNotEmpty && _selectedTaskIds.containsAll(visibleIds);
    final sections = _categorizeTasks(filteredTasks);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadTasks,
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header (Normal or Multi-Select Mode)
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _isSelectionMode
                      ? Row(
                          key: const ValueKey('selection_header'),
                          children: [
                            Text(
                              '${_selectedTaskIds.length} selected',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () => _toggleSelectAll(filteredTasks),
                              child: Text(
                                isAllVisibleSelected ? 'Unselect All' : 'Select All',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: _selectedTaskIds.isNotEmpty ? _deleteSelectedTasks : null,
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                color: _selectedTaskIds.isNotEmpty
                                    ? AppColors.priorityImpText
                                    : AppColors.textMuted,
                                size: 22,
                              ),
                              tooltip: 'Delete Selected',
                            ),
                            TextButton(
                              onPressed: () => setState(() {
                                _isSelectionMode = false;
                                _selectedTaskIds.clear();
                              }),
                              child: const Text(
                                'Cancel',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Row(
                          key: const ValueKey('normal_header'),
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tasks',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Everything you need to get done.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            if (filteredTasks.isNotEmpty)
                              SoftButton(
                                onPressed: () => _toggleSelectionMode(),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                borderRadius: 12,
                                isPrimary: false,
                                backgroundColor: AppColors.primaryContainer,
                                foregroundColor: AppColors.primary,
                                child: const Row(
                                  children: [
                                    Icon(Icons.checklist_rounded, size: 16, color: AppColors.primary),
                                    SizedBox(width: 6),
                                    Text('Select', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(height: 20),

                // Search bar
                SoftTextField(
                  controller: _searchController,
                  hintText: 'Search tasks...',
                  prefixIcon: const Icon(Icons.search, color: AppColors.textMuted, size: 20),
                  onChanged: (_) => _loadTasks(),
                ),
                const SizedBox(height: 16),

                // Quick Add
                QuickAddBar(onTaskAdded: _loadTasks),
                const SizedBox(height: 16),

                // Filter pills
                Row(
                  children: _TaskFilter.values.map((filter) {
                    final isSelected = _selectedFilter == filter;
                    final label = switch (filter) {
                      _TaskFilter.all => 'All',
                      _TaskFilter.pending => 'Pending',
                      _TaskFilter.completed => 'Completed',
                    };

                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedFilter = filter),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primaryContainer : AppColors.cardSurface,
                            borderRadius: BorderRadius.circular(20),
                            border: isSelected
                                ? Border.all(color: AppColors.primary, width: 1.5)
                                : null,
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              color: isSelected ? AppColors.primary : AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),

                // Task sections
                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: CircularProgressIndicator(color: AppColors.primary),
                    ),
                  )
                else if (sections.isEmpty)
                  EmptyStateWidget(
                    title: _searchController.text.trim().isNotEmpty
                        ? 'No matching tasks'
                        : _selectedFilter == _TaskFilter.completed
                            ? 'No completed tasks'
                            : _selectedFilter == _TaskFilter.pending
                                ? 'No pending tasks'
                                : 'No tasks yet',
                    subtitle: _searchController.text.trim().isNotEmpty
                        ? 'Try a different keyword.'
                        : 'Add your first task to get started.',
                    onAddTask: _searchController.text.trim().isEmpty
                        ? _openAddTaskScreen
                        : null,
                  )
                else
                  ...sections.entries.map((entry) {
                    final sectionTitle = entry.key;
                    final sectionTasks = entry.value;

                    Color? sectionColor;
                    IconData? sectionIcon;
                    if (sectionTitle == 'Overdue') {
                      sectionColor = AppColors.priorityImpText;
                      sectionIcon = Icons.warning_amber_rounded;
                    } else if (sectionTitle == 'Today') {
                      sectionColor = AppColors.primary;
                      sectionIcon = Icons.today_rounded;
                    } else if (sectionTitle == 'Upcoming') {
                      sectionColor = AppColors.accentBlue;
                      sectionIcon = Icons.upcoming_rounded;
                    } else {
                      sectionColor = AppColors.accentMint;
                      sectionIcon = Icons.check_circle_outline_rounded;
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(sectionIcon, size: 18, color: sectionColor),
                            const SizedBox(width: 8),
                            Text(
                              '$sectionTitle (${sectionTasks.length})',
                              style: TextStyle(
                                color: sectionColor,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: sectionTasks.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final task = sectionTasks[index];
                            return _buildTaskCard(task, sectionTitle);
                          },
                        ),
                        const SizedBox(height: 24),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: SoftButton(
        onPressed: _openAddTaskScreen,
        borderRadius: 30,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text('Add Task', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCard(TaskModel task, String section) {
    final dateLabel = _formatTaskDate(task);
    final showDateLabel = section != 'Today';
    final isSelected = task.id != null && _selectedTaskIds.contains(task.id);

    return GestureDetector(
      onLongPress: () {
        if (!_isSelectionMode && task.id != null) {
          _toggleSelectionMode(initialTaskId: task.id);
        }
      },
      child: SoftCard(
        onTap: () {
          if (_isSelectionMode && task.id != null) {
            _toggleTaskSelection(task.id!);
          } else {
            _openEditTask(task);
          }
        },
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        backgroundColor: isSelected
            // ignore: deprecated_member_use
            ? AppColors.primaryContainer.withOpacity(0.6)
            : AppColors.cardSurface,
        border: isSelected ? Border.all(color: AppColors.primary, width: 1.5) : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Selection checkbox (when in multi-select mode) OR Completion checkbox
            if (_isSelectionMode)
              GestureDetector(
                onTap: task.id != null ? () => _toggleTaskSelection(task.id!) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected ? AppColors.primary : Colors.white,
                    border: isSelected
                        ? null
                        : Border.all(color: AppColors.textMuted, width: 2),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
              )
            else
              GestureDetector(
                onTap: () => _toggleTaskStatus(task),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: task.isCompleted ? AppColors.accentMint : Colors.white,
                    border: task.isCompleted
                        ? null
                        : Border.all(color: AppColors.textMuted, width: 2),
                  ),
                  child: task.isCompleted
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
              ),
            const SizedBox(width: 14),
            // Task info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Time & date row
                  if ((task.taskTime != null && task.taskTime!.isNotEmpty) || showDateLabel)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          if (task.taskTime != null && task.taskTime!.isNotEmpty) ...[
                            const Icon(Icons.access_time_rounded, size: 12, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text(
                              task.taskTime!,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                          if (task.taskTime != null && task.taskTime!.isNotEmpty && showDateLabel)
                            const SizedBox(width: 8),
                          if (showDateLabel)
                            Text(
                              dateLabel,
                              style: TextStyle(
                                color: section == 'Overdue'
                                    ? AppColors.priorityImpText
                                    : AppColors.textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                  Text(
                    task.title,
                    style: TextStyle(
                      color: task.isCompleted ? AppColors.textMuted : AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (task.description != null && task.description!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      task.description!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        // ignore: deprecated_member_use
                        color: AppColors.textSecondary.withOpacity(0.8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            PriorityBadge(priority: task.priority),
          ],
        ),
      ),
    );
  }
}
