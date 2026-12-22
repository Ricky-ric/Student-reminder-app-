// Language: Dart (Flutter)
// Purpose: Initializes Flutter bindings and local notification channels before launching the UI.

import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  // Required before calling platform channels (like flutter_local_notifications) in main()
  WidgetsFlutterBinding.ensureInitialized();

  // Load saved theme mode from shared preferences
  await AppTheme.loadSavedThemeMode();

  // Initialize Android notification channel and request permission
  await NotificationService.instance.init();

  runApp(const CampusAssignmentApp());
}

class CampusAssignmentApp extends StatelessWidget {
  const CampusAssignmentApp({super.key});

@override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppTheme.modeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Campus Assignment Reminder',
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          home: const HomeScreen(),
        );
      },
    );
  }
}