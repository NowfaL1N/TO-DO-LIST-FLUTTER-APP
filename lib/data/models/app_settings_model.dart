const Object _sentinel = Object();

class AppSettingsModel {
  final int? id;
  final String dayStartTime;
  final String dayEndTime;
  final bool showOlderPendingTasks;
  final String? profileName;
  final String? profileImagePath;

  const AppSettingsModel({
    this.id = 1,
    this.dayStartTime = '06:00',
    this.dayEndTime = '22:00',
    this.showOlderPendingTasks = false,
    this.profileName,
    this.profileImagePath,
  });

  AppSettingsModel copyWith({
    int? id,
    String? dayStartTime,
    String? dayEndTime,
    bool? showOlderPendingTasks,
    Object? profileName = _sentinel,
    Object? profileImagePath = _sentinel,
  }) {
    return AppSettingsModel(
      id: id ?? this.id,
      dayStartTime: dayStartTime ?? this.dayStartTime,
      dayEndTime: dayEndTime ?? this.dayEndTime,
      showOlderPendingTasks: showOlderPendingTasks ?? this.showOlderPendingTasks,
      profileName: profileName == _sentinel ? this.profileName : profileName as String?,
      profileImagePath: profileImagePath == _sentinel ? this.profileImagePath : profileImagePath as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id ?? 1,
      'day_start_time': dayStartTime,
      'day_end_time': dayEndTime,
      'show_older_pending_tasks': showOlderPendingTasks ? 1 : 0,
      'profile_name': profileName,
      'profile_image_path': profileImagePath,
    };
  }

  factory AppSettingsModel.fromMap(Map<String, dynamic> map) {
    return AppSettingsModel(
      id: map['id'] as int?,
      dayStartTime: map['day_start_time'] as String? ?? '06:00',
      dayEndTime: map['day_end_time'] as String? ?? '22:00',
      showOlderPendingTasks: (map['show_older_pending_tasks'] as int? ?? 0) == 1,
      profileName: map['profile_name'] as String?,
      profileImagePath: map['profile_image_path'] as String?,
    );
  }
}
