import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import 'soft_button.dart';
import 'soft_card.dart';
import 'soft_icon_container.dart';

class EmptyStateWidget extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onAddTask;

  const EmptyStateWidget({
    super.key,
    this.title = 'Nothing planned yet',
    this.subtitle = 'Add your first task for today.',
    this.onAddTask,
  });

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SoftIconContainer(
              icon: Icons.checklist_rtl_rounded,
              iconColor: AppColors.primary,
              backgroundColor: AppColors.primaryContainer,
              size: 64,
              iconSize: 32,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
              textAlign: TextAlign.center,
            ),
            if (onAddTask != null) ...[
              const SizedBox(height: 20),
              SoftButton(
                onPressed: onAddTask!,
                borderRadius: 14,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 18, color: Colors.white),
                    SizedBox(width: 6),
                    Text('Add Task'),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
