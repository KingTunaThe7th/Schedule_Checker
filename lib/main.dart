import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'data/roster_repository.dart';
import 'parsing/pdf_roster_importer.dart';
import 'state/roster_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The app uses the pdfrx *engine* APIs directly (no viewer widget), so the
  // native PDFium bindings must be initialised explicitly.
  await pdfrxFlutterInitialize();

  // Local, on-device storage for the last imported roster.
  await Hive.initFlutter();

  final repository = await RosterRepository.open();
  final controller = RosterController(repository, const PdfRosterImporter());

  runApp(ScheduleCheckerApp(controller: controller));

  // Restore the previous session in the background (shows a spinner meanwhile).
  await controller.bootstrap();
}
