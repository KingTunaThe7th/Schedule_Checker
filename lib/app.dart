import 'package:material_ui/material_ui.dart';

import 'state/roster_controller.dart';
import 'theme/app_theme.dart';
import 'ui/home_screen.dart';

class ScheduleCheckerApp extends StatelessWidget {
  const ScheduleCheckerApp({super.key, required this.controller});

  final RosterController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shift Calendar',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: HomeScreen(controller: controller),
    );
  }
}
