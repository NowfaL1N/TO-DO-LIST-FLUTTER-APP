import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/database_service.dart';
import '../../core/services/notification_service.dart';
import '../../data/models/app_settings_model.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/soft_button.dart';
import '../../shared/widgets/soft_card.dart';
import '../../shared/widgets/soft_icon_container.dart';
import 'edit_profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppSettingsModel _settings = const AppSettingsModel();
  bool _isLoading = true;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = await DatabaseService.instance.getSettings();
    if (mounted) {
      setState(() {
        _settings = settings;
        _isLoading = false;
      });
    }
  }

  TimeOfDay _parseTime(String timeStr) {
    try {
      final parts = timeStr.split(':');
      return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    } catch (_) {
      return const TimeOfDay(hour: 6, minute: 0);
    }
  }

  String _formatTimeString(String timeStr) {
    try {
      final parts = timeStr.split(':');
      final now = DateTime.now();
      final dt = DateTime(now.year, now.month, now.day, int.parse(parts[0]), int.parse(parts[1]));
      return DateFormat('hh:mm a').format(dt);
    } catch (_) {
      return timeStr;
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
      _loadSettings();
    }
  }

  Future<void> _pickStartTime() async {
    final current = _parseTime(_settings.dayStartTime);
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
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
      final newStartTime = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      
      if (newStartTime == _settings.dayEndTime) {
        setState(() {
          _validationError = 'Day start and day end cannot be the same.';
        });
        return;
      }

      setState(() {
        _validationError = null;
        _settings = _settings.copyWith(dayStartTime: newStartTime);
      });

      await _saveSettings();
    }
  }

  Future<void> _pickEndTime() async {
    final current = _parseTime(_settings.dayEndTime);
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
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
      final newEndTime = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';

      if (newEndTime == _settings.dayStartTime) {
        setState(() {
          _validationError = 'Day start and day end cannot be the same.';
        });
        return;
      }

      setState(() {
        _validationError = null;
        _settings = _settings.copyWith(dayEndTime: newEndTime);
      });

      await _saveSettings();
    }
  }

  Future<void> _toggleShowOlderTasks(bool value) async {
    setState(() {
      _settings = _settings.copyWith(showOlderPendingTasks: value);
    });
    await _saveSettings();
  }

  Future<void> _saveSettings() async {
    await DatabaseService.instance.updateSettings(_settings);
    await NotificationService.instance.scheduleDailySummaries();

    if (mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Settings saved successfully',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          backgroundColor: AppColors.accentMint,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  ImageProvider? _getAvatarImage() {
    final path = _settings.profileImagePath;
    if (path == null || path.isEmpty) return null;
    if (kIsWeb) return NetworkImage(path);
    final file = File(path);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final avatarImage = _getAvatarImage();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              const Text(
                'Settings',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 20),

              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                )
              else ...[
                // Profile Card Section
                SoftCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 58,
                        height: 58,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primaryContainer,
                        ),
                        child: ClipOval(
                          child: avatarImage != null
                              ? Image(
                                  image: avatarImage,
                                  fit: BoxFit.cover,
                                  width: 58,
                                  height: 58,
                                )
                              : const Icon(
                                  Icons.person_rounded,
                                  size: 32,
                                  color: AppColors.primary,
                                ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _settings.profileName != null && _settings.profileName!.isNotEmpty
                                  ? _settings.profileName!
                                  : 'Set your name',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Your productivity space',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SoftButton(
                        onPressed: _openEditProfile,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        borderRadius: 14,
                        isPrimary: false,
                        backgroundColor: AppColors.primaryContainer,
                        foregroundColor: AppColors.primary,
                        child: const Text('Edit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Section: Daily Schedule
                const SectionHeader(title: 'Daily Schedule'),
                const SizedBox(height: 12),

                if (_validationError != null) ...[
                  SoftCard(
                    backgroundColor: AppColors.priorityImpBg,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, color: AppColors.priorityImpText, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _validationError!,
                            style: const TextStyle(
                              color: AppColors.priorityImpText,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Day Starts Card
                SoftCard(
                  onTap: _pickStartTime,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const SoftIconContainer(
                        icon: Icons.wb_sunny_rounded,
                        iconColor: Colors.amber,
                        backgroundColor: AppColors.cardSurface,
                        size: 44,
                        iconSize: 22,
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Day starts',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Morning summary notification time',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _formatTimeString(_settings.dayStartTime),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Day Ends Card
                SoftCard(
                  onTap: _pickEndTime,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const SoftIconContainer(
                        icon: Icons.nights_stay_rounded,
                        iconColor: AppColors.primary,
                        backgroundColor: AppColors.cardSurface,
                        size: 44,
                        iconSize: 22,
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Day ends',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'End-of-day summary notification time',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _formatTimeString(_settings.dayEndTime),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Section: Task Visibility
                const SectionHeader(title: 'Task Visibility'),
                const SizedBox(height: 12),

                SoftCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const SoftIconContainer(
                        icon: Icons.history_toggle_off_rounded,
                        iconColor: AppColors.primary,
                        backgroundColor: AppColors.cardSurface,
                        size: 44,
                        iconSize: 22,
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Show older pending tasks',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Show pending tasks from before yesterday',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _settings.showOlderPendingTasks,
                        onChanged: _toggleShowOlderTasks,
                        activeThumbColor: AppColors.primary,
                        activeTrackColor: AppColors.primaryContainer,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Section: Application Info
                const SectionHeader(title: 'About'),
                const SizedBox(height: 12),

                const SoftCard(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    children: [
                      SoftIconContainer(
                        icon: Icons.check_circle_rounded,
                        iconColor: Colors.white,
                        backgroundColor: AppColors.primary,
                        size: 44,
                        iconSize: 22,
                      ),
                      SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Now-To-Do',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Version 1.0.0 • Neumorphic Productivity',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
