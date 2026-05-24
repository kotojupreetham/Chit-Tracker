import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'utils/app_theme.dart';
import 'screens/groups_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase is optional — don't crash if unavailable
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    // App works fully offline without Firebase
  }

  runApp(const ChitManagerApp());
}

class ChitManagerApp extends StatelessWidget {
  const ChitManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const GroupsScreen(),
    );
  }
}
