import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_checker/models/shuttle_schedule.dart';
import 'package:schedule_checker/services/bus_alarm_scheduler.dart';
import 'package:schedule_checker/state/shuttle_alarm_controller.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'shuttle_fakes.dart';

void main() {
  late tz.Location phnomPenh;
  late MemoryShuttleAlarmStore store;
  late FakeBusAlarmScheduler scheduler;
  late tz.TZDateTime now;
  late ShuttleAlarmController controller;

  final tenAm = pnhToKtiTrips.firstWhere((t) => t.departureLabel == '10:00');

  setUpAll(() {
    tz_data.initializeTimeZones();
    phnomPenh = tz.getLocation(shuttleTimeZoneName);
  });

  setUp(() async {
    store = MemoryShuttleAlarmStore();
    scheduler = FakeBusAlarmScheduler();
    now = tz.TZDateTime(phnomPenh, 2026, 12, 24, 7, 0);
    controller = ShuttleAlarmController(
      store,
      scheduler,
      location: phnomPenh,
      now: () => now,
      autoScheduleExpiry: false,
    );
    await controller.bootstrap();
  });

  tearDown(() {
    controller.dispose();
  });

  test('enables the next 2h-before alarm today and persists it', () async {
    expect(controller.activeAlarmCount, 0);

    final error = await controller.setAlarm(tenAm, true);
    expect(error, isNull);
    expect(controller.isEnabled(tenAm), isTrue);
    expect(controller.activeAlarmCount, 1);
    expect(controller.nextRunLabel(tenAm), 'Today, 08:00');
    expect(
      scheduler.scheduled.single.scheduledAt,
      tz.TZDateTime(phnomPenh, 2026, 12, 24, 8, 0),
    );
    expect(store.alarms.keys, [tenAm.id]);
  });

  test('rolls over to tomorrow once the alarm time has passed', () async {
    now = tz.TZDateTime(phnomPenh, 2026, 12, 24, 8, 1);

    final error = await controller.setAlarm(tenAm, true);

    expect(error, isNull);
    expect(controller.nextRunLabel(tenAm), 'Tomorrow, 08:00');
    expect(
      scheduler.scheduled.single.scheduledAt,
      tz.TZDateTime(phnomPenh, 2026, 12, 25, 8, 0),
    );
  });

  test('turning the switch off cancels the notification', () async {
    await controller.setAlarm(tenAm, true);

    final error = await controller.setAlarm(tenAm, false);

    expect(error, isNull);
    expect(controller.isEnabled(tenAm), isFalse);
    expect(scheduler.cancelled, [tenAm.id]);
    expect(scheduler.pending, isEmpty);
    expect(store.alarms, isEmpty);
  });

  test(
    'permission denials leave the switch off with a clear message',
    () async {
      for (final entry in {
        BusAlarmPermissionStatus.notificationsDenied:
            ShuttleAlarmController.notificationsDeniedMessage,
        BusAlarmPermissionStatus.exactAlarmsDenied:
            ShuttleAlarmController.exactAlarmsDeniedMessage,
        BusAlarmPermissionStatus.unavailable:
            ShuttleAlarmController.unavailableMessage,
      }.entries) {
        scheduler.permission = entry.key;

        final error = await controller.setAlarm(tenAm, true);

        expect(error, entry.value);
        expect(controller.isEnabled(tenAm), isFalse);
        expect(store.alarms, isEmpty);
        expect(scheduler.scheduled, isEmpty);
      }
    },
  );

  test(
    'reverse direction and failed scheduling never enable an alarm',
    () async {
      final reverseError = await controller.setAlarm(ktiToPnhTrips.first, true);
      expect(reverseError, ShuttleAlarmController.unsupportedRouteMessage);
      expect(scheduler.scheduled, isEmpty);

      scheduler.scheduleError = StateError('platform failure');
      final failed = await controller.setAlarm(tenAm, true);
      expect(failed, ShuttleAlarmController.scheduleFailedMessage);
      expect(controller.isEnabled(tenAm), isFalse);
      expect(store.alarms, isEmpty);
    },
  );

  test('bootstrap restores future alarms that are still pending', () async {
    final scheduled = tz.TZDateTime(phnomPenh, 2026, 12, 24, 8, 0);
    store.alarms = {tenAm.id: scheduled.toUtc()};
    scheduler.pending.add(tenAm.id);
    final restored = ShuttleAlarmController(
      store,
      scheduler,
      location: phnomPenh,
      now: () => now,
      autoScheduleExpiry: false,
    );
    addTearDown(restored.dispose);

    await restored.bootstrap();

    expect(restored.isEnabled(tenAm), isTrue);
    expect(restored.nextRunLabel(tenAm), 'Today, 08:00');
  });

  test('bootstrap drops past alarms and alarms missing from the OS', () async {
    final past = tz.TZDateTime(phnomPenh, 2026, 12, 24, 6, 0);
    final future = tz.TZDateTime(phnomPenh, 2026, 12, 24, 10, 0);
    final second = pnhToKtiTrips.firstWhere((t) => t.departureLabel == '11:00');
    store.alarms = {tenAm.id: past.toUtc(), second.id: future.toUtc()};
    scheduler.pending.add(second.id);
    final restored = ShuttleAlarmController(
      store,
      scheduler,
      location: phnomPenh,
      now: () => now,
      autoScheduleExpiry: false,
    );
    addTearDown(restored.dispose);

    await restored.bootstrap();

    expect(restored.isEnabled(tenAm), isFalse);
    expect(restored.isEnabled(second), isTrue);
    expect(store.alarms.keys, [second.id]);
  });

  test('reconcile clears a fired alarm when the app resumes', () async {
    await controller.setAlarm(tenAm, true);
    scheduler.pending.remove(tenAm.id);
    now = tz.TZDateTime(phnomPenh, 2026, 12, 24, 8, 0, 5);

    await controller.reconcilePending();

    expect(controller.isEnabled(tenAm), isFalse);
    expect(controller.activeAlarmCount, 0);
    expect(store.alarms, isEmpty);
  });
}
