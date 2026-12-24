import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schedule_checker/data/roster_repository.dart';
import 'package:schedule_checker/models/roster.dart';
import 'package:schedule_checker/models/shuttle_schedule.dart';
import 'package:schedule_checker/parsing/roster_importer.dart';
import 'package:schedule_checker/services/bus_alarm_scheduler.dart';
import 'package:schedule_checker/state/roster_controller.dart';
import 'package:schedule_checker/state/shuttle_alarm_controller.dart';
import 'package:schedule_checker/theme/app_theme.dart';
import 'package:schedule_checker/ui/home_screen.dart';
import 'package:schedule_checker/ui/widgets/bus_times_view.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'shuttle_fakes.dart';

class _FakeBox implements Box<String> {
  final Map<dynamic, dynamic> _data = {};

  @override
  String? get(dynamic key, {String? defaultValue}) =>
      (_data[key] as String?) ?? defaultValue;

  @override
  Future<void> put(dynamic key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(dynamic key) async {
    _data.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedImporter implements RosterImporter {
  @override
  Future<Roster> importRoster({
    required String filePath,
    required String fileName,
  }) async {
    throw UnimplementedError();
  }
}

void main() {
  late tz.Location phnomPenh;

  setUpAll(() {
    tz_data.initializeTimeZones();
    phnomPenh = tz.getLocation(shuttleTimeZoneName);
  });

  ShuttleAlarmController buildAlarmController({
    MemoryShuttleAlarmStore? store,
    FakeBusAlarmScheduler? scheduler,
  }) {
    final controller = ShuttleAlarmController(
      store ?? MemoryShuttleAlarmStore(),
      scheduler ?? FakeBusAlarmScheduler(),
      location: phnomPenh,
      now: () => tz.TZDateTime(phnomPenh, 2026, 12, 24, 7, 0),
      autoScheduleExpiry: false,
    );
    return controller;
  }

  Future<Widget> pumpHome(
    WidgetTester tester, {
    required RosterController rosterController,
    required ShuttleAlarmController alarmController,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: HomeScreen(
          controller: rosterController,
          alarmController: alarmController,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return const SizedBox.shrink();
  }

  group('BusTimesView', () {
    testWidgets('lists the PDF schedule and switches routes', (tester) async {
      final store = MemoryShuttleAlarmStore();
      final scheduler = FakeBusAlarmScheduler();
      final controller = buildAlarmController(
        store: store,
        scheduler: scheduler,
      );
      addTearDown(controller.dispose);
      await controller.bootstrap();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: BusTimesView(controller: controller)),
        ),
      );

      expect(find.text('Company shuttle schedule'), findsOneWidget);
      expect(
        find.textContaining('Updated $shuttleScheduleUpdatedLabel'),
        findsOneWidget,
      );
      expect(find.text('PNH → KTI'), findsWidgets);
      expect(find.textContaining('PPIA → TIA'), findsOneWidget);

      // 21 PNH -> KTI trips, each with an alarm switch.
      expect(find.byKey(const ValueKey('bus-trip-pnh-kti-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('bus-trip-pnh-kti-21')), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(21));
      expect(find.text('Alarm 08:00'), findsOneWidget);
      expect(find.text('Alarm 19:00'), findsOneWidget);

      await tester.tap(find.text('KTI → PNH'));
      await tester.pumpAndSettle();

      expect(find.textContaining('TIA → PPIA'), findsOneWidget);
      expect(find.byKey(const ValueKey('bus-trip-pnh-kti-01')), findsNothing);
      expect(find.byKey(const ValueKey('bus-trip-kti-pnh-01')), findsOneWidget);
      expect(find.byKey(const ValueKey('bus-trip-kti-pnh-25')), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      expect(find.textContaining('Alarm '), findsNothing);
    });

    testWidgets('tapping a PNH -> KTI switch schedules its alarm', (
      tester,
    ) async {
      final store = MemoryShuttleAlarmStore();
      final scheduler = FakeBusAlarmScheduler();
      final controller = buildAlarmController(
        store: store,
        scheduler: scheduler,
      );
      addTearDown(controller.dispose);
      await controller.bootstrap();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: BusTimesView(controller: controller)),
        ),
      );

      final firstTrip = pnhToKtiTrips.first;
      await tester.tap(
        find.byKey(ValueKey('bus-alarm-switch-${firstTrip.id}')),
      );
      await tester.pumpAndSettle();

      expect(controller.isEnabled(firstTrip), isTrue);
      expect(controller.activeAlarmCount, 1);
      expect(scheduler.scheduled.single.trip.id, firstTrip.id);
      expect(store.alarms.keys, [firstTrip.id]);
      expect(find.text('1 alarm set'), findsOneWidget);
      expect(find.text('Tomorrow, 01:30'), findsOneWidget);
      expect(find.text('2h before'), findsNWidgets(20));
    });

    testWidgets('shows the permission error and leaves the switch off', (
      tester,
    ) async {
      final store = MemoryShuttleAlarmStore();
      final scheduler = FakeBusAlarmScheduler()
        ..permission = BusAlarmPermissionStatus.notificationsDenied;
      final controller = buildAlarmController(
        store: store,
        scheduler: scheduler,
      );
      addTearDown(controller.dispose);
      await controller.bootstrap();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(body: BusTimesView(controller: controller)),
        ),
      );

      final firstTrip = pnhToKtiTrips.first;
      await tester.tap(
        find.byKey(ValueKey('bus-alarm-switch-${firstTrip.id}')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(ShuttleAlarmController.notificationsDeniedMessage),
        findsOneWidget,
      );
      expect(controller.isEnabled(firstTrip), isFalse);
      expect(controller.activeAlarmCount, 0);
      expect(scheduler.scheduled, isEmpty);
      final toggle = tester.widget<Switch>(
        find.byKey(ValueKey('bus-alarm-switch-${firstTrip.id}')),
      );
      expect(toggle.value, isFalse);
    });
  });

  group('HomeScreen side panel', () {
    late RosterController rosterController;
    late ShuttleAlarmController alarmController;

    setUp(() async {
      rosterController = RosterController(
        RosterRepository(_FakeBox()),
        _UnusedImporter(),
      );
      await rosterController.bootstrap();
      alarmController = buildAlarmController();
      await alarmController.bootstrap();
    });

    tearDown(() {
      rosterController.dispose();
      alarmController.dispose();
    });

    testWidgets('phone drawer navigates to Bus Time without a roster', (
      tester,
    ) async {
      await pumpHome(
        tester,
        rosterController: rosterController,
        alarmController: alarmController,
      );

      expect(find.text('Shift Calendar'), findsOneWidget);
      expect(find.text('No roster yet'), findsOneWidget);
      expect(find.byKey(const ValueKey('side-panel-bus-time')), findsNothing);

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('side-panel-bus-time')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('side-panel-shift-calendar')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('side-panel-bus-time')));
      await tester.pumpAndSettle();

      expect(find.text('Bus Time'), findsOneWidget);
      expect(find.byKey(const ValueKey('side-panel-bus-time')), findsNothing);
      expect(find.text('Company shuttle schedule'), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(21));
      expect(find.text('No roster yet'), findsNothing);
      // Calendar-only app-bar actions are hidden on Bus Time.
      expect(find.byTooltip('Import another roster PDF'), findsNothing);

      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('side-panel-shift-calendar')));
      await tester.pumpAndSettle();

      expect(find.text('Shift Calendar'), findsOneWidget);
      expect(find.text('No roster yet'), findsOneWidget);
      expect(find.byTooltip('Import another roster PDF'), findsOneWidget);
    });

    testWidgets('wide layouts keep the side panel visible', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await pumpHome(
        tester,
        rosterController: rosterController,
        alarmController: alarmController,
      );

      expect(find.byIcon(Icons.menu), findsNothing);
      expect(
        find.byKey(const ValueKey('side-panel-shift-calendar')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('side-panel-bus-time')), findsOneWidget);
      expect(find.text('Shift Calendar'), findsWidgets);

      await tester.tap(find.byKey(const ValueKey('side-panel-bus-time')));
      await tester.pumpAndSettle();

      expect(find.text('Bus Time'), findsWidgets);
      expect(
        find.byKey(const ValueKey('side-panel-shift-calendar')),
        findsOneWidget,
      );
      expect(find.text('Company shuttle schedule'), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(21));

      // Enabling an alarm updates both the view and the sidebar badge.
      final trip = pnhToKtiTrips.first;
      await tester.tap(find.byKey(ValueKey('bus-alarm-switch-${trip.id}')));
      await tester.pumpAndSettle();
      expect(alarmController.activeAlarmCount, 1);
      expect(find.text('1 alarm set'), findsOneWidget);
    });
  });
}
