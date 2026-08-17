import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../enums/task_priority.dart';

class PriorityBadge extends StatelessWidget {
  final TaskPriority priority;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  const PriorityBadge({
    super.key,
    required this.priority,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    this.fontSize = 11.0,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color textColor;

    switch (priority) {
      case TaskPriority.imp:
        bg = AppColors.priorityImpBg;
        textColor = AppColors.priorityImpText;
        break;
      case TaskPriority.needToComplete:
        bg = AppColors.priorityNeedBg;
        textColor = AppColors.priorityNeedText;
        break;
      case TaskPriority.notImp:
        bg = AppColors.priorityNotImpBg;
        textColor = AppColors.priorityNotImpText;
        break;
    }

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(30.0),
      ),
      child: Text(
        priority.label,
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
