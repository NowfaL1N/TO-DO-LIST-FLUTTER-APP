import 'package:flutter/material.dart';
import 'core/constants/app_constants.dart';
import 'core/services/database_service.dart';
import 'core/services/notification_service.dart';
import 'features/main_navigation_screen.dart';
import 'shared/themes/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize DatabaseService safely across Web and Native platforms
  await DatabaseService.instance.init();
  // Initialize NotificationService and request local notification permissions
  await NotificationService.instance.initialize();
  await NotificationService.instance.requestPermissions();
  await NotificationService.instance.scheduleDailySummaries();

  runApp(const NowToDoApp());

  // Check if app was launched by tapping a notification after first frame
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.checkAppLaunchNotification();
  });
}

class NowToDoApp extends StatelessWidget {
  const NowToDoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: NotificationService.navigatorKey,
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      themeMode: ThemeMode.light,
      home: const MainNavigationScreen(),
    );
  }
}
