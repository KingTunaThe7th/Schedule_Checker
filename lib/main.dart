import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'app.dart';
import 'data/roster_repository.dart';
import 'data/shuttle_alarm_repository.dart';
import 'parsing/pdf_roster_importer.dart';
import 'services/bus_alarm_scheduler.dart';
import 'state/roster_controller.dart';
import 'state/shuttle_alarm_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The app uses the pdfrx *engine* APIs directly (no viewer widget), so the
  // native PDFium bindings must be initialised explicitly.
  await pdfrxFlutterInitialize();

  // Local, on-device storage for the last imported roster and shuttle alarms.
  await Hive.initFlutter();

  initializeShuttleTimeZones();

  final repository = await RosterRepository.open();
  final controller = RosterController(repository, const PdfRosterImporter());

  final alarmStore = await HiveShuttleAlarmStore.open();
  BusAlarmScheduler alarmScheduler;
  try {
    alarmScheduler = await LocalBusAlarmScheduler.create();
  } catch (_) {
    alarmScheduler = const UnavailableBusAlarmScheduler();
  }
  final alarmController = ShuttleAlarmController(alarmStore, alarmScheduler);

  runApp(
    ScheduleCheckerApp(
      controller: controller,
      alarmController: alarmController,
    ),
  );

  // Restore the previous session in the background (shows a spinner meanwhile).
  await Future.wait([controller.bootstrap(), alarmController.bootstrap()]);
}
