// Language: Dart (Flutter)
// Purpose: Initializes Flutter bindings and local notification channels before launching the UI.

import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  // Required before calling platform channels (like flutter_local_notifications) in main()
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Android notification channel and request permission
  await NotificationService.instance.init();

  runApp(const CampusAssignmentApp());
}

class CampusAssignmentApp extends StatelessWidget {
  const CampusAssignmentApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Campus Assignment Reminder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}