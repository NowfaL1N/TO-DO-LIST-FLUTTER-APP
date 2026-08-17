import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import 'soft_button.dart';
import 'soft_card.dart';
import 'soft_icon_container.dart';

Future<bool> showConfirmDeleteDialog(
  BuildContext context, {
  int count = 1,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final isPlural = count > 1;
      final title = isPlural ? 'Delete $count tasks?' : 'Delete task?';
      final subtitle = isPlural
          ? 'Are you sure you want to delete these $count tasks? This action cannot be undone.'
          : 'Are you sure you want to delete this task? This action cannot be undone.';

      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: SoftCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SoftIconContainer(
                icon: Icons.delete_outline_rounded,
                iconColor: AppColors.priorityImpText,
                backgroundColor: AppColors.priorityImpBg,
                size: 56,
                iconSize: 28,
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
              const SizedBox(height: 8),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SoftButton(
                      onPressed: () => Navigator.pop(context, false),
                      isPrimary: false,
                      backgroundColor: AppColors.primaryContainer,
                      foregroundColor: AppColors.primary,
                      borderRadius: 14,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: const Center(
                        child: Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SoftButton(
                      onPressed: () => Navigator.pop(context, true),
                      isPrimary: false,
                      backgroundColor: AppColors.priorityImpBg,
                      foregroundColor: AppColors.priorityImpText,
                      borderRadius: 14,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: const Center(
                        child: Text(
                          'Delete',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  return result ?? false;
}
