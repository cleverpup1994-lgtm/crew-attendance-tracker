import 'package:flutter/material.dart';

import 'logic/crew_store.dart';
import 'screens/home_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = CrewStore(PrefsStorage());
  await store.load();
  runApp(CrewAttendanceApp(store: store));
}

class CrewAttendanceApp extends StatelessWidget {
  const CrewAttendanceApp({super.key, required this.store});

  final CrewStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Crew Attendance',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: HomeScreen(store: store),
    );
  }
}
