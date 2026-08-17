import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/database_service.dart';
import '../../data/models/task_model.dart';
import '../../shared/enums/task_priority.dart';
import 'soft_button.dart';

class QuickAddBar extends StatefulWidget {
  final VoidCallback onTaskAdded;

  const QuickAddBar({super.key, required this.onTaskAdded});

  @override
  State<QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<QuickAddBar> {
  final _controller = TextEditingController();
  bool _isAdding = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addQuickTask() async {
    final title = _controller.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Enter a task first.'),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    setState(() => _isAdding = true);

    final now = DateTime.now();
    final task = TaskModel(
      title: title,
      taskDate: DateTime(now.year, now.month, now.day),
      priority: TaskPriority.needToComplete,
      reminderEnabled: false,
      createdAt: now,
    );

    await DatabaseService.instance.insertTask(task);
    _controller.clear();

    setState(() => _isAdding = false);
    widget.onTaskAdded();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppColors.softShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              onSubmitted: (_) => _addQuickTask(),
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
              ),
              decoration: const InputDecoration(
                hintText: 'What needs to be done?',
                hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 14),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SoftButton(
            onPressed: _isAdding ? () {} : _addQuickTask,
            borderRadius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: _isAdding
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Add', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
