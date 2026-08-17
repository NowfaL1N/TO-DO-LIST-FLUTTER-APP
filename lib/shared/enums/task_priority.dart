enum TaskPriority {
  imp,
  notImp,
  needToComplete,
}

extension TaskPriorityExtension on TaskPriority {
  String get value {
    switch (this) {
      case TaskPriority.imp:
        return 'imp';
      case TaskPriority.notImp:
        return 'notImp';
      case TaskPriority.needToComplete:
        return 'needToComplete';
    }
  }

  String get label {
    switch (this) {
      case TaskPriority.imp:
        return 'IMP';
      case TaskPriority.notImp:
        return 'NOT-IMP';
      case TaskPriority.needToComplete:
        return 'NEED-TO-COMPLETE';
    }
  }

  static TaskPriority fromString(String val) {
    switch (val) {
      case 'imp':
        return TaskPriority.imp;
      case 'notImp':
        return TaskPriority.notImp;
      case 'needToComplete':
      default:
        return TaskPriority.needToComplete;
    }
  }
}
