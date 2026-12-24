import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/shuttle_schedule.dart';

void initializeShuttleTimeZones() {
  tz_data.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation(shuttleTimeZoneName));
}

enum BusAlarmPermissionStatus {
  granted,
  notificationsDenied,
  exactAlarmsDenied,
  unavailable,
}

/// Small seam around Android alarm scheduling so the controller can be tested
/// without invoking platform channels.
abstract class BusAlarmScheduler {
  Future<BusAlarmPermissionStatus> ensurePermissions();

  Future<void> schedule({
    required ShuttleTrip trip,
    required DateTime scheduledAt,
  });

  Future<void> cancel(ShuttleTrip trip);

  /// Trip IDs whose notification is still pending in the OS.
  Future<Set<String>> pendingTripIds();
}

/// Fallback used when the notification plugin cannot be initialised.
class UnavailableBusAlarmScheduler implements BusAlarmScheduler {
  const UnavailableBusAlarmScheduler();

  @override
  Future<BusAlarmPermissionStatus> ensurePermissions() async =>
      BusAlarmPermissionStatus.unavailable;

  @override
  Future<void> schedule({
    required ShuttleTrip trip,
    required DateTime scheduledAt,
  }) async {
    throw UnsupportedError('Bus alarms are unavailable.');
  }

  @override
  Future<void> cancel(ShuttleTrip trip) async {}

  @override
  Future<Set<String>> pendingTripIds() async => const {};
}

class LocalBusAlarmScheduler implements BusAlarmScheduler {
  LocalBusAlarmScheduler._(this._plugin, this._android, this._location);

  static const String channelId = 'bus_alarm_v2';
  static const String channelName = 'Bus alarms';
  static const String channelDescription =
      'Reminder two hours before a PNH to KTI company shuttle departure.';

  final FlutterLocalNotificationsPlugin _plugin;
  final AndroidFlutterLocalNotificationsPlugin? _android;
  final tz.Location _location;

  static Future<LocalBusAlarmScheduler> create() async {
    initializeShuttleTimeZones();
    final location = tz.getLocation(shuttleTimeZoneName);

    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_bus_alarm'),
      ),
    );

    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    return LocalBusAlarmScheduler._(plugin, android, location);
  }

  static int notificationIdFor(ShuttleTrip trip) => 7100 + trip.number;

  @override
  Future<BusAlarmPermissionStatus> ensurePermissions() async {
    final android = _android;
    if (android == null) return BusAlarmPermissionStatus.unavailable;
    try {
      var notificationsEnabled =
          await android.areNotificationsEnabled() ?? true;
      if (!notificationsEnabled) {
        await android.requestNotificationsPermission();
        notificationsEnabled = await android.areNotificationsEnabled() ?? true;
      }
      if (!notificationsEnabled) {
        return BusAlarmPermissionStatus.notificationsDenied;
      }

      var exactAlarmsEnabled =
          await android.canScheduleExactNotifications() ?? true;
      if (!exactAlarmsEnabled) {
        await android.requestExactAlarmsPermission();
        exactAlarmsEnabled =
            await android.canScheduleExactNotifications() ?? true;
      }
      if (!exactAlarmsEnabled) {
        return BusAlarmPermissionStatus.exactAlarmsDenied;
      }
      return BusAlarmPermissionStatus.granted;
    } catch (_) {
      return BusAlarmPermissionStatus.unavailable;
    }
  }

  @override
  Future<void> schedule({
    required ShuttleTrip trip,
    required DateTime scheduledAt,
  }) async {
    if (trip.alarmMinutes == null) {
      throw ArgumentError('Alarms are only supported for PNH → KTI trips.');
    }
    final scheduled = tz.TZDateTime.from(scheduledAt, _location);
    await _plugin.zonedSchedule(
      id: notificationIdFor(trip),
      title: 'Bus in 2 hours: ${trip.departureLabel} ${trip.route.label}',
      body:
          '${trip.route.label} departs at ${trip.departureLabel} '
          'and arrives at ${trip.arrivalLabel}.',
      scheduledDate: scheduled,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          enableVibration: true,
          playSound: true,
          fullScreenIntent: true,
          // Notification.FLAG_INSISTENT (4) repeats alarm sound/vibration until dismissed.
          additionalFlags: Int32List.fromList(<int>[4]),
          visibility: NotificationVisibility.public,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      payload: trip.id,
    );
  }

  @override
  Future<void> cancel(ShuttleTrip trip) async {
    await _plugin.cancel(id: notificationIdFor(trip));
  }

  @override
  Future<Set<String>> pendingTripIds() async {
    final pending = await _plugin.pendingNotificationRequests();
    final pendingIds = pending.map((request) => request.id).toSet();
    return {
      for (final trip in pnhToKtiTrips)
        if (pendingIds.contains(notificationIdFor(trip))) trip.id,
    };
  }
}
