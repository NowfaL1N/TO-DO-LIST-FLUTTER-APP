import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/database_service.dart';
import '../../core/services/notification_service.dart';
import '../../data/models/app_settings_model.dart';
import '../../data/models/task_model.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/priority_badge.dart';
import '../../shared/widgets/quick_add_bar.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../../shared/widgets/soft_icon_container.dart';
import '../settings/edit_profile_screen.dart';
import '../tasks/screens/add_task_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<List<TaskModel>> _tasksFuture;
  late Future<List<TaskModel>> _yesterdayTasksFuture;
  late Future<List<TaskModel>> _olderPendingFuture;
  late Future<AppSettingsModel> _settingsFuture;

  bool _showOlderTasksManually = false;
  bool _dismissedOlderPrompt = false;
  bool _dismissedRollover = false;

  @override
  void initState() {
    super.initState();
    _refreshDashboard();
    DatabaseService.instance.settingsNotifier.addListener(_onSettingsChanged);
    DatabaseService.instance.tasksChangeNotifier.addListener(_onTasksChanged);
  }

  @override
  void dispose() {
    DatabaseService.instance.settingsNotifier.removeListener(_onSettingsChanged);
    DatabaseService.instance.tasksChangeNotifier.removeListener(_onTasksChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) {
      setState(() {
        _settingsFuture = Future.value(DatabaseService.instance.settingsNotifier.value);
      });
    }
  }

  void _onTasksChanged() {
    if (mounted) {
      _refreshDashboard();
    }
  }

  void _refreshDashboard() {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));

    setState(() {
      _tasksFuture = DatabaseService.instance.getTasksByDate(now);
      _yesterdayTasksFuture = DatabaseService.instance.getTasksByDate(yesterday);
      _olderPendingFuture = DatabaseService.instance.getPendingTasksBeforeDate(yesterday);
      _settingsFuture = DatabaseService.instance.getSettings();
    });
  }

  Future<void> _openAddTaskScreen() async {
    final result = await Navigator.push<bool>(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const AddTaskScreen(),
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
      _refreshDashboard();
    }
  }

  Future<void> _openEditProfile() async {
    final result = await Navigator.push<bool>(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const EditProfileScreen(),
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
      _refreshDashboard();
    }
  }

  Future<void> _toggleTaskStatus(TaskModel task) async {
    await DatabaseService.instance.toggleTaskCompletion(task);
  }

  ImageProvider? _getAvatarImage(String? path) {
    if (path == null || path.isEmpty) return null;
    if (kIsWeb) return NetworkImage(path);
    final file = File(path);
    if (file.existsSync()) return FileImage(file);
    return null;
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

  List<TaskModel> _sortTodayTasks(List<TaskModel> tasks) {
    final timedPending = tasks
        .where((t) => !t.isCompleted && t.taskTime != null && t.taskTime!.isNotEmpty)
        .toList()
      ..sort((a, b) => _parseTimeToMinutes(a.taskTime).compareTo(_parseTimeToMinutes(b.taskTime)));

    final untimedPending = tasks
        .where((t) => !t.isCompleted && (t.taskTime == null || t.taskTime!.isEmpty))
        .toList();

    final completed = tasks.where((t) => t.isCompleted).toList();

    return [...timedPending, ...untimedPending, ...completed];
  }

  Map<DateTime, List<TaskModel>> _groupTasksByDate(List<TaskModel> tasks) {
    final Map<DateTime, List<TaskModel>> grouped = {};
    for (final task in tasks) {
      final dateKey = DateTime(task.taskDate.year, task.taskDate.month, task.taskDate.day);
      grouped.putIfAbsent(dateKey, () => []).add(task);
    }
    return grouped;
  }

  // --- Smart Rollover Actions ---

  Future<void> _moveAllToToday(List<TaskModel> pendingTasks) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final task in pendingTasks) {
      final updated = task.copyWith(taskDate: today);
      await DatabaseService.instance.updateTask(updated);

      if (task.id != null) {
        await NotificationService.instance.cancelTaskReminder(task.id!);
        await NotificationService.instance.scheduleTaskReminder(updated);
      }
    }

    await NotificationService.instance.scheduleDailySummaries();
    _refreshDashboard();
  }

  Future<void> _showChooseTasksSheet(List<TaskModel> pendingTasks) async {
    final selected = <int>{};

    final result = await showModalBottomSheet<Set<int>>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.65,
              ),
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.textMuted,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Choose Tasks to Move',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Select which tasks to move to today.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: pendingTasks.length,
                      separatorBuilder: (context, idx) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final task = pendingTasks[index];
                        final isChecked = selected.contains(task.id);

                        return SoftCard(
                          onTap: () {
                            setSheetState(() {
                              if (isChecked) {
                                selected.remove(task.id);
                              } else {
                                selected.add(task.id!);
                              }
                            });
                          },
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          backgroundColor: isChecked
                              ? AppColors.primaryContainer
                              : AppColors.cardSurface,
                          child: Row(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isChecked ? AppColors.primary : Colors.white,
                                  border: isChecked
                                      ? null
                                      : Border.all(color: AppColors.textMuted, width: 2),
                                ),
                                child: isChecked
                                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.title,
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (task.taskTime != null && task.taskTime!.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        task.taskTime!,
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              PriorityBadge(
                                priority: task.priority,
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: SoftButton(
                      onPressed: selected.isEmpty
                          ? () => Navigator.pop(context)
                          : () => Navigator.pop(context, selected),
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        selected.isEmpty
                            ? 'Cancel'
                            : 'Move ${selected.length} task${selected.length > 1 ? 's' : ''} to today',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (result != null && result.isNotEmpty) {
      final tasksToMove = pendingTasks.where((t) => result.contains(t.id)).toList();
      await _moveAllToToday(tasksToMove);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String formattedDate = DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => _refreshDashboard(),
          color: AppColors.primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: FutureBuilder<AppSettingsModel>(
              future: _settingsFuture,
              builder: (context, settingsSnapshot) {
                final settings = settingsSnapshot.data ?? const AppSettingsModel();
                final avatarImage = _getAvatarImage(settings.profileImagePath);
                final userName = settings.profileName;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Top App Bar Header (Brand Logo, Title & Profile Avatar)
                    Row(
                      children: [
                        const SoftIconContainer(
                          icon: Icons.check_circle_rounded,
                          iconColor: Colors.white,
                          backgroundColor: AppColors.primary,
                          size: 42,
                          iconSize: 22,
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Now-To-Do',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const Spacer(),
                        // Header Profile Avatar
                        GestureDetector(
                          onTap: _openEditProfile,
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primaryContainer,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x0C000000),
                                  offset: Offset(0, 4),
                                  blurRadius: 12,
                                ),
                              ],
                            ),
                            child: ClipOval(
                              child: avatarImage != null
                                  ? Image(
                                      image: avatarImage,
                                      fit: BoxFit.cover,
                                      width: 42,
                                      height: 42,
                                    )
                                  : const Icon(
                                      Icons.person_rounded,
                                      size: 22,
                                      color: AppColors.primary,
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Greeting & Today Summary Card
                    FutureBuilder<List<TaskModel>>(
                      future: _yesterdayTasksFuture,
                      builder: (context, yesterdaySnapshot) {
                        final yesterdayTasks = yesterdaySnapshot.data ?? [];
                        final yesterdayPendingCount = yesterdayTasks.where((t) => !t.isCompleted).length;

                        return FutureBuilder<List<TaskModel>>(
                          future: _tasksFuture,
                          builder: (context, todaySnapshot) {
                            final todayTasks = todaySnapshot.data ?? [];
                            final todayCount = todayTasks.length;

                            String summaryText;
                            if (todayCount == 0 && yesterdayPendingCount == 0) {
                              summaryText = 'Nothing planned today • You\'re all caught up 🎉';
                            } else if (todayCount == 0) {
                              summaryText = 'Nothing planned today • $yesterdayPendingCount pending from yesterday';
                            } else if (yesterdayPendingCount == 0) {
                              summaryText = '$todayCount task${todayCount > 1 ? 's' : ''} today • Yesterday is clear';
                            } else {
                              summaryText = '$todayCount task${todayCount > 1 ? 's' : ''} today • $yesterdayPendingCount pending from yesterday';
                            }

                            return SoftCard(
                              // ignore: deprecated_member_use
                              backgroundColor: AppColors.primaryContainer.withOpacity(0.7),
                              padding: const EdgeInsets.all(22.0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          formattedDate,
                                          style: const TextStyle(
                                            color: AppColors.primary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          userName != null && userName.trim().isNotEmpty
                                              ? 'Good day, ${userName.trim()}! 👋'
                                              : 'Good day! 👋',
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          summaryText,
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 20),

                    // Daily Progress Card
                    FutureBuilder<List<TaskModel>>(
                      future: _tasksFuture,
                      builder: (context, snapshot) {
                        final tasks = snapshot.data ?? [];
                        final total = tasks.length;
                        final completed = tasks.where((t) => t.isCompleted).length;

                        if (total == 0) {
                          return const SizedBox();
                        }

                        final percentage = (completed / total * 100).round();
                        final progress = completed / total;
                        final isAllDone = completed == total;

                        return Column(
                          children: [
                            SoftCard(
                              backgroundColor: AppColors.accentMintLight,
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.pie_chart_rounded, size: 18, color: AppColors.accentMint),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'Today\'s Progress',
                                        style: TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        isAllDone ? 'All done! 🎉' : '$percentage%',
                                        style: TextStyle(
                                          color: isAllDone ? AppColors.accentMint : AppColors.textSecondary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  // Animated progress bar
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
                                                color: AppColors.accentMint.withOpacity(0.15),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                            ),
                                            FractionallySizedBox(
                                              widthFactor: value,
                                              child: Container(
                                                height: 10,
                                                decoration: BoxDecoration(
                                                  gradient: const LinearGradient(
                                                    colors: [AppColors.accentMint, Color(0xFF66D9C5)],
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
                                    '$completed of $total task${total > 1 ? 's' : ''} completed',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                        );
                      },
                    ),

                    // Quick Add
                    QuickAddBar(onTaskAdded: _refreshDashboard),
                    const SizedBox(height: 24),

                    // Yesterday's Pending Section with Smart Rollover
                    FutureBuilder<List<TaskModel>>(
                      future: _yesterdayTasksFuture,
                      builder: (context, yesterdaySnapshot) {
                        final yesterdayTasks = yesterdaySnapshot.data ?? [];
                        final pendingYesterday = yesterdayTasks.where((t) => !t.isCompleted).toList();

                        if (pendingYesterday.isEmpty || _dismissedRollover) return const SizedBox();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SectionHeader(title: 'Yesterday\'s Pending'),
                            const SizedBox(height: 4),
                            Text(
                              '${pendingYesterday.length} task${pendingYesterday.length > 1 ? 's' : ''} from yesterday ${pendingYesterday.length > 1 ? 'are' : 'is'} still pending.',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 12),
                            // Rollover action buttons
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                SoftButton(
                                  onPressed: () => _moveAllToToday(pendingYesterday),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  borderRadius: 12,
                                  child: const Text('Move to today', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ),
                                SoftButton(
                                  onPressed: () => _showChooseTasksSheet(pendingYesterday),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  borderRadius: 12,
                                  isPrimary: false,
                                  backgroundColor: AppColors.cardSurface,
                                  foregroundColor: AppColors.primary,
                                  child: const Text('Choose tasks', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ),
                                TextButton(
                                  onPressed: () => setState(() => _dismissedRollover = true),
                                  child: const Text(
                                    'Keep for later',
                                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: pendingYesterday.length,
                              separatorBuilder: (context, index) => const SizedBox(height: 10),
                              itemBuilder: (context, index) {
                                final task = pendingYesterday[index];
                                return SoftCard(
                                  onTap: () async {
                                    final res = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(builder: (context) => AddTaskScreen(taskToEdit: task)),
                                    );
                                    if (res == true) _refreshDashboard();
                                  },
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      GestureDetector(
                                        onTap: () => _toggleTaskStatus(task),
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(color: AppColors.textMuted, width: 2),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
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
                                              style: const TextStyle(
                                                color: AppColors.textPrimary,
                                                fontSize: 15,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      PriorityBadge(priority: task.priority),
                                    ],
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 28),
                          ],
                        );
                      },
                    ),

                    // Today's Tasks Section Header
                    SectionHeader(
                      title: 'Today\'s Tasks',
                      trailing: TextButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.tune_rounded, size: 16, color: AppColors.primary),
                        label: const Text(
                          'Filter',
                          style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Dynamic Sorted Today's Tasks List / Empty State from SQLite
                    FutureBuilder<List<TaskModel>>(
                      future: _tasksFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(32.0),
                              child: CircularProgressIndicator(color: AppColors.primary),
                            ),
                          );
                        }

                        final rawTasks = snapshot.data ?? [];
                        final tasks = _sortTodayTasks(rawTasks);

                        if (tasks.isEmpty) {
                          return EmptyStateWidget(
                            onAddTask: _openAddTaskScreen,
                          );
                        }

                        return ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: tasks.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final task = tasks[index];
                            return SoftCard(
                              onTap: () async {
                                final res = await Navigator.push<bool>(
                                  context,
                                  MaterialPageRoute(builder: (context) => AddTaskScreen(taskToEdit: task)),
                                );
                                if (res == true) _refreshDashboard();
                              },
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
                        );
                      },
                    ),
                    const SizedBox(height: 28),

                    // Older Pending Tasks Section & Prompt Banner
                    FutureBuilder<List<TaskModel>>(
                      future: _olderPendingFuture,
                      builder: (context, olderSnapshot) {
                        final olderTasks = olderSnapshot.data ?? [];
                        if (olderTasks.isEmpty) return const SizedBox();

                        final shouldShowOlderTasks = settings.showOlderPendingTasks || _showOlderTasksManually;

                        if (shouldShowOlderTasks) {
                          // Render Grouped Older Pending Tasks
                          final grouped = _groupTasksByDate(olderTasks);
                          final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const SectionHeader(title: 'Older Pending Tasks'),
                                  if (!settings.showOlderPendingTasks)
                                    TextButton(
                                      onPressed: () => setState(() => _showOlderTasksManually = false),
                                      child: const Text('Hide', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ...sortedDates.map((dateKey) {
                                final dateStr = DateFormat('MMMM d, yyyy').format(dateKey);
                                final dateTasks = grouped[dateKey]!;
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(left: 4.0, bottom: 8.0, top: 4.0),
                                      child: Text(
                                        'From $dateStr',
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    ListView.separated(
                                      shrinkWrap: true,
                                      physics: const NeverScrollableScrollPhysics(),
                                      itemCount: dateTasks.length,
                                      separatorBuilder: (context, index) => const SizedBox(height: 10),
                                      itemBuilder: (context, index) {
                                        final task = dateTasks[index];
                                        return SoftCard(
                                          onTap: () async {
                                            final res = await Navigator.push<bool>(
                                              context,
                                              MaterialPageRoute(builder: (context) => AddTaskScreen(taskToEdit: task)),
                                            );
                                            if (res == true) _refreshDashboard();
                                          },
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                          child: Row(
                                            children: [
                                              GestureDetector(
                                                onTap: () => _toggleTaskStatus(task),
                                                child: Container(
                                                  width: 26,
                                                  height: 26,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    border: Border.all(color: AppColors.textMuted, width: 2),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Text(
                                                  task.title,
                                                  style: const TextStyle(
                                                    color: AppColors.textPrimary,
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              PriorityBadge(priority: task.priority),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                );
                              }),
                            ],
                          );
                        } else if (!_dismissedOlderPrompt) {
                          // Render Soft Prompt Banner
                          return SoftCard(
                            padding: const EdgeInsets.all(18),
                            backgroundColor: AppColors.accentPeachLight,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.history_toggle_off_rounded, color: AppColors.accentPeach, size: 22),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'You have ${olderTasks.length} older pending task${olderTasks.length > 1 ? 's' : ''} from before yesterday.',
                                        style: const TextStyle(
                                          color: AppColors.textPrimary,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    SoftButton(
                                      onPressed: () => setState(() => _showOlderTasksManually = true),
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                      borderRadius: 12,
                                      child: const Text('View older tasks', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                    ),
                                    const SizedBox(width: 10),
                                    TextButton(
                                      onPressed: () => setState(() => _dismissedOlderPrompt = true),
                                      child: const Text(
                                        'Not now',
                                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }

                        return const SizedBox();
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      // Soft Floating Action Button for Add Task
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
}
