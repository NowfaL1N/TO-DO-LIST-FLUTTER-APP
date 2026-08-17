import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/database_service.dart';
import '../../data/models/task_model.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/priority_badge.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../../shared/widgets/soft_text_field.dart';
import '../tasks/screens/add_task_screen.dart';

enum HistoryViewMode { dateView, allTasks, weeklyReview }
enum HistoryTaskFilter { all, completed, pending }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchController = TextEditingController();
  
  DateTime _selectedDate = DateTime.now();
  HistoryViewMode _viewMode = HistoryViewMode.dateView;
  HistoryTaskFilter _selectedFilter = HistoryTaskFilter.all;

  List<TaskModel> _tasks = [];
  bool _isLoading = true;

  // Weekly review state
  DateTime _weekStart = DateTime.now();
  List<TaskModel> _weekTasks = [];
  bool _isLoadingWeek = true;

  @override
  void initState() {
    super.initState();
    _initWeekStart();
    _loadHistory();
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
      _loadHistory();
    }
  }

  void _initWeekStart() {
    final now = DateTime.now();
    // Current week's Monday
    final currentMonday = now.subtract(Duration(days: now.weekday - 1));
    // Previous week's Monday
    _weekStart = DateTime(currentMonday.year, currentMonday.month, currentMonday.day)
        .subtract(const Duration(days: 7));
  }

  DateTime get _weekEnd => _weekStart.add(const Duration(days: 6));

  Future<void> _loadHistory() async {
    setState(() => _isLoading = true);

    final searchQuery = _searchController.text.trim();
    List<TaskModel> resultTasks = [];

    if (searchQuery.isNotEmpty) {
      resultTasks = await DatabaseService.instance.searchTasks(searchQuery);
    } else if (_viewMode == HistoryViewMode.dateView) {
      resultTasks = await DatabaseService.instance.getTasksByDate(_selectedDate);
    } else if (_viewMode == HistoryViewMode.allTasks) {
      resultTasks = await DatabaseService.instance.getAllTasks();
    }

    if (_viewMode == HistoryViewMode.weeklyReview) {
      await _loadWeekData();
    }

    if (mounted) {
      setState(() {
        _tasks = resultTasks;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadWeekData() async {
    setState(() => _isLoadingWeek = true);

    final tasks = await DatabaseService.instance.getTasksBetweenDates(_weekStart, _weekEnd);

    if (mounted) {
      setState(() {
        _weekTasks = tasks;
        _isLoadingWeek = false;
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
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
        _viewMode = HistoryViewMode.dateView;
      });
      _loadHistory();
    }
  }

  Future<void> _toggleTaskStatus(TaskModel task) async {
    await DatabaseService.instance.toggleTaskCompletion(task);
  }

  Future<void> _openEditTask(TaskModel task) async {
    final result = await Navigator.push<bool>(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => AddTaskScreen(taskToEdit: task),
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
      _loadHistory();
    }
  }

  List<TaskModel> _filterTasks(List<TaskModel> taskList) {
    if (_selectedFilter == HistoryTaskFilter.completed) {
      return taskList.where((t) => t.isCompleted).toList();
    } else if (_selectedFilter == HistoryTaskFilter.pending) {
      return taskList.where((t) => !t.isCompleted).toList();
    }
    return taskList;
  }

  Map<DateTime, List<TaskModel>> _groupTasksByDate(List<TaskModel> taskList) {
    final Map<DateTime, List<TaskModel>> grouped = {};
    for (final task in taskList) {
      final dateKey = DateTime(task.taskDate.year, task.taskDate.month, task.taskDate.day);
      grouped.putIfAbsent(dateKey, () => []).add(task);
    }
    return grouped;
  }

  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year && date.month == now.month && date.day == now.day) {
      return 'Today (${DateFormat('MMM d, yyyy').format(date)})';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (date.year == yesterday.year && date.month == yesterday.month && date.day == yesterday.day) {
      return 'Yesterday (${DateFormat('MMM d, yyyy').format(date)})';
    }
    return DateFormat('EEEE, MMMM d, yyyy').format(date);
  }

  // Weekly review helpers
  Map<int, List<TaskModel>> _groupByWeekday(List<TaskModel> tasks) {
    final Map<int, List<TaskModel>> grouped = {};
    for (int i = 1; i <= 7; i++) {
      grouped[i] = [];
    }
    for (final task in tasks) {
      final wd = task.taskDate.weekday; // 1=Mon, 7=Sun
      grouped[wd]!.add(task);
    }
    return grouped;
  }

  String _weekdayLabel(int weekday) {
    const labels = ['', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return labels[weekday];
  }

  @override
  Widget build(BuildContext context) {
    final isSearchActive = _searchController.text.trim().isNotEmpty;
    final filteredTasks = _filterTasks(_tasks);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadHistory,
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                const Text(
                  'History',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Your tasks, all in one place.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),

                // Search Bar Widget
                SoftTextField(
                  controller: _searchController,
                  hintText: 'Search tasks...',
                  prefixIcon: const Icon(Icons.search, color: AppColors.textMuted, size: 20),
                  onChanged: (_) => _loadHistory(),
                ),
                const SizedBox(height: 20),

                // View Mode Switcher (Date View / All Tasks / Weekly Review)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _viewModeButton('Date View', HistoryViewMode.dateView, isSearchActive),
                      const SizedBox(width: 8),
                      _viewModeButton('All Tasks', HistoryViewMode.allTasks, isSearchActive),
                      const SizedBox(width: 8),
                      _viewModeButton('Weekly Review', HistoryViewMode.weeklyReview, isSearchActive),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // View content
                if (_viewMode == HistoryViewMode.weeklyReview && !isSearchActive)
                  _buildWeeklyReview()
                else ...[
                  // Date Navigation Bar (Only visible in Date View mode & when search is inactive)
                  if (_viewMode == HistoryViewMode.dateView && !isSearchActive) ...[
                    SoftCard(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                              });
                              _loadHistory();
                            },
                            icon: const Icon(Icons.chevron_left_rounded, color: AppColors.primary, size: 24),
                          ),
                          GestureDetector(
                            onTap: _pickDate,
                            child: Row(
                              children: [
                                const Icon(Icons.calendar_month_outlined, color: AppColors.primary, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  _formatDateHeader(_selectedDate),
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            children: [
                              IconButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedDate = _selectedDate.add(const Duration(days: 1));
                                  });
                                  _loadHistory();
                                },
                                icon: const Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 24),
                              ),
                              SoftButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedDate = DateTime.now();
                                  });
                                  _loadHistory();
                                },
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                borderRadius: 10,
                                isPrimary: false,
                                backgroundColor: AppColors.primaryContainer,
                                foregroundColor: AppColors.primary,
                                child: const Text('Today', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Filter Pills (All, Completed, Pending)
                  Row(
                    children: HistoryTaskFilter.values.map((filter) {
                      final isSelected = _selectedFilter == filter;
                      final label = filter == HistoryTaskFilter.all
                          ? 'All'
                          : filter == HistoryTaskFilter.completed
                              ? 'Completed'
                              : 'Pending';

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
                              border: isSelected ? Border.all(color: AppColors.primary, width: 1.5) : null,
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

                  // Task List / Grouped Archive View / Empty State
                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: CircularProgressIndicator(color: AppColors.primary),
                      ),
                    )
                  else if (filteredTasks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16.0),
                      child: EmptyStateWidget(
                        title: isSearchActive ? 'No matching tasks' : 'No tasks on this day',
                        subtitle: isSearchActive
                            ? 'Try searching with a different keyword.'
                            : 'Your history will appear here once you add tasks.',
                        onAddTask: null,
                      ),
                    )
                  else if (_viewMode == HistoryViewMode.allTasks || isSearchActive)
                    // Grouped by Date (Newest first)
                    Builder(
                      builder: (context) {
                        final grouped = _groupTasksByDate(filteredTasks);
                        final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: sortedDates.map((dateKey) {
                            final dateTasks = grouped[dateKey]!;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SectionHeader(title: DateFormat('EEEE, MMMM d, yyyy').format(dateKey)),
                                const SizedBox(height: 10),
                                ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: dateTasks.length,
                                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    final task = dateTasks[index];
                                    return _buildTaskCard(task);
                                  },
                                ),
                                const SizedBox(height: 20),
                              ],
                            );
                          }).toList(),
                        );
                      },
                    )
                  else
                    // Single Date View List
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: filteredTasks.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final task = filteredTasks[index];
                        return _buildTaskCard(task);
                      },
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _viewModeButton(String label, HistoryViewMode mode, bool isSearchActive) {
    final bool isActive;
    if (isSearchActive) {
      isActive = false;
    } else {
      isActive = _viewMode == mode;
    }

    return SoftButton(
      onPressed: () {
        setState(() => _viewMode = mode);
        _loadHistory();
      },
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      borderRadius: 14,
      isPrimary: isActive,
      backgroundColor: isActive ? AppColors.primary : AppColors.cardSurface,
      foregroundColor: isActive ? Colors.white : AppColors.textSecondary,
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
    );
  }

  Widget _buildWeeklyReview() {
    if (_isLoadingWeek) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32.0),
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }

    final total = _weekTasks.length;
    final completed = _weekTasks.where((t) => t.isCompleted).length;
    final pending = total - completed;
    final completionRate = total > 0 ? (completed / total * 100).round() : 0;
    final progress = total > 0 ? completed / total : 0.0;

    final weekStartStr = DateFormat('MMM d').format(_weekStart);
    final weekEndStr = DateFormat('MMM d, yyyy').format(_weekEnd);

    final byWeekday = _groupByWeekday(_weekTasks);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Week navigation
        SoftCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    _weekStart = _weekStart.subtract(const Duration(days: 7));
                  });
                  _loadWeekData();
                },
                icon: const Icon(Icons.chevron_left_rounded, color: AppColors.primary, size: 24),
              ),
              Flexible(
                child: Text(
                  '$weekStartStr – $weekEndStr',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    _weekStart = _weekStart.add(const Duration(days: 7));
                  });
                  _loadWeekData();
                },
                icon: const Icon(Icons.chevron_right_rounded, color: AppColors.primary, size: 24),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        if (total == 0)
          const EmptyStateWidget(
            title: 'No tasks recorded this week',
            subtitle: 'Tasks will appear here once you add them.',
          )
        else ...[
          // Summary card
          SoftCard(
            // ignore: deprecated_member_use
            backgroundColor: AppColors.primaryContainer.withOpacity(0.7),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.insights_rounded, size: 20, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text(
                      'Your Week',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _weekMetric('$completed', 'Completed', AppColors.accentMint),
                    const SizedBox(width: 16),
                    _weekMetric('$total', 'Total', AppColors.primary),
                    const SizedBox(width: 16),
                    _weekMetric('$pending', 'Pending', AppColors.secondaryPink),
                  ],
                ),
                const SizedBox(height: 16),
                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) {
                      return Stack(
                        children: [
                          Container(
                            height: 10,
                            decoration: BoxDecoration(
                              // ignore: deprecated_member_use
                              color: AppColors.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: value,
                            child: Container(
                              height: 10,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [AppColors.primaryLight, AppColors.primary],
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '$completionRate% completion rate',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Daily breakdown
          const SectionHeader(title: 'Daily Breakdown'),
          const SizedBox(height: 12),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (int wd = 1; wd <= 7; wd++) ...[
                  _buildDayRow(wd, byWeekday[wd]!),
                  if (wd < 7)
                    Divider(
                      height: 16,
                      // ignore: deprecated_member_use
                      color: AppColors.textMuted.withOpacity(0.2),
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _weekMetric(String value, String label, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayRow(int weekday, List<TaskModel> tasks) {
    final total = tasks.length;
    final completed = tasks.where((t) => t.isCompleted).length;
    final dayDate = _weekStart.add(Duration(days: weekday - 1));
    final isToday = _isToday(dayDate);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              _weekdayLabel(weekday),
              style: TextStyle(
                color: isToday ? AppColors.primary : AppColors.textSecondary,
                fontSize: 12,
                fontWeight: isToday ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: total > 0
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total > 0 ? completed / total : 0,
                      minHeight: 6,
                      backgroundColor: AppColors.primaryContainer,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        completed == total ? AppColors.accentMint : AppColors.primary,
                      ),
                    ),
                  )
                : Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.primaryContainer,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 36,
            child: Text(
              total > 0 ? '$completed/$total' : '—',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: total > 0 ? AppColors.textPrimary : AppColors.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  Widget _buildTaskCard(TaskModel task) {
    return SoftCard(
      onTap: () => _openEditTask(task),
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
                border: task.isCompleted ? null : Border.all(color: AppColors.textMuted, width: 2),
              ),
              child: task.isCompleted ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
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
          // Priority Badge (IMP, NOT-IMP, NEED-TO-COMPLETE)
          PriorityBadge(priority: task.priority),
        ],
      ),
    );
  }
}
