import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/database_service.dart';
import '../../data/models/task_model.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/priority_badge.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../tasks/screens/add_task_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  
  Map<DateTime, List<TaskModel>> _monthTasks = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTasksForMonth(_focusedDay);
    DatabaseService.instance.tasksChangeNotifier.addListener(_onTasksChanged);
  }

  @override
  void dispose() {
    DatabaseService.instance.tasksChangeNotifier.removeListener(_onTasksChanged);
    super.dispose();
  }

  void _onTasksChanged() {
    if (mounted) {
      _loadTasksForMonth(_focusedDay);
    }
  }

  DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  Future<void> _loadTasksForMonth(DateTime month) async {
    setState(() => _isLoading = true);

    final firstDay = DateTime(month.year, month.month, 1);
    final lastDay = DateTime(month.year, month.month + 1, 0, 23, 59, 59);

    final tasks = await DatabaseService.instance.getTasksBetweenDates(firstDay, lastDay);

    final Map<DateTime, List<TaskModel>> grouped = {};
    for (final task in tasks) {
      final dateKey = _normalizeDate(task.taskDate);
      grouped.putIfAbsent(dateKey, () => []).add(task);
    }

    if (mounted) {
      setState(() {
        _monthTasks = grouped;
        _isLoading = false;
      });
    }
  }

  List<TaskModel> _getTasksForDay(DateTime day) {
    return _monthTasks[_normalizeDate(day)] ?? [];
  }

  Future<void> _openAddTaskScreen({TaskModel? taskToEdit}) async {
    final result = await Navigator.push<bool>(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => AddTaskScreen(
          taskToEdit: taskToEdit,
          initialDate: _selectedDay,
        ),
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

    if (result == true) {
      _loadTasksForMonth(_focusedDay);
    }
  }

  Future<void> _toggleTaskStatus(TaskModel task) async {
    await DatabaseService.instance.toggleTaskCompletion(task);
  }

  @override
  Widget build(BuildContext context) {
    final String formattedSelectedDate = DateFormat('EEEE, MMMM d, yyyy').format(_selectedDay);
    final selectedDayTasks = _getTasksForDay(_selectedDay);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _loadTasksForMonth(_focusedDay),
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Calendar Header & Today Quick Action
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Calendar',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                    SoftButton(
                      onPressed: () {
                        final today = DateTime.now();
                        setState(() {
                          _focusedDay = today;
                          _selectedDay = today;
                        });
                        _loadTasksForMonth(today);
                      },
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      borderRadius: 14,
                      isPrimary: false,
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: AppColors.primary,
                      child: const Row(
                        children: [
                          Icon(Icons.today_rounded, size: 16, color: AppColors.primary),
                          SizedBox(width: 6),
                          Text('Today', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // TableCalendar Container Card
                SoftCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                  child: TableCalendar<TaskModel>(
                    firstDay: DateTime(2020),
                    lastDay: DateTime(2030),
                    focusedDay: _focusedDay,
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    eventLoader: _getTasksForDay,
                    startingDayOfWeek: StartingDayOfWeek.monday,
                    headerStyle: HeaderStyle(
                      titleCentered: true,
                      formatButtonVisible: false,
                      titleTextStyle: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      leftChevronIcon: const Icon(Icons.chevron_left_rounded, color: AppColors.primary, size: 24),
                      rightChevronIcon: const Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 24),
                    ),
                    calendarStyle: CalendarStyle(
                      // Today highlight: Soft lavender circular background
                      todayDecoration: const BoxDecoration(
                        color: AppColors.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      todayTextStyle: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.bold,
                      ),
                      // Selected day highlight: Primary purple circle with shadow
                      selectedDecoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        boxShadow: AppColors.buttonShadow,
                      ),
                      selectedTextStyle: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                      defaultTextStyle: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                      weekendTextStyle: const TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                      outsideTextStyle: const TextStyle(
                        color: AppColors.textMuted,
                      ),
                    ),
                    calendarBuilders: CalendarBuilders(
                      // Custom pastel dot markers below dates with tasks
                      markerBuilder: (context, day, tasks) {
                        if (tasks.isEmpty) return const SizedBox();
                        final count = tasks.length > 3 ? 3 : tasks.length;
                        return Positioned(
                          bottom: 4,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: List.generate(count, (index) {
                              return Container(
                                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSameDay(_selectedDay, day)
                                      ? Colors.white
                                      : AppColors.primary,
                                ),
                              );
                            }),
                          ),
                        );
                      },
                    ),
                    onDaySelected: (selectedDay, focusedDay) {
                      setState(() {
                        _selectedDay = selectedDay;
                        _focusedDay = focusedDay;
                      });
                    },
                    onPageChanged: (focusedDay) {
                      _focusedDay = focusedDay;
                      _loadTasksForMonth(focusedDay);
                    },
                  ),
                ),
                const SizedBox(height: 28),

                // Selected Date Tasks Section Header
                SectionHeader(
                  title: formattedSelectedDate,
                ),
                const SizedBox(height: 14),

                // Dynamic Tasks List for Selected Date / Empty State
                if (_isLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32.0),
                      child: CircularProgressIndicator(color: AppColors.primary),
                    ),
                  )
                else if (selectedDayTasks.isEmpty)
                  EmptyStateWidget(
                    onAddTask: () => _openAddTaskScreen(),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: selectedDayTasks.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final task = selectedDayTasks[index];
                      return SoftCard(
                        onTap: () => _openAddTaskScreen(taskToEdit: task),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Task Completion Checkbox Button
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
                            // Task Time (if set), Title, and Description
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (task.taskTime != null && task.taskTime!.isNotEmpty) ...[
                                    Row(
                                      children: [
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
                                    ),
                                    const SizedBox(height: 3),
                                  ],
                                  Text(
                                    task.title,
                                    style: TextStyle(
                                      color: task.isCompleted
                                          ? AppColors.textMuted
                                          : AppColors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      decoration: task.isCompleted
                                          ? TextDecoration.lineThrough
                                          : null,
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
                            // Priority Badge (IMP, NOT-IMP, NEED-TO-COMPLETE)
                            PriorityBadge(priority: task.priority),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
      // Soft Floating Action Button pre-filling selected date
      floatingActionButton: SoftButton(
        onPressed: () => _openAddTaskScreen(),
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
}
