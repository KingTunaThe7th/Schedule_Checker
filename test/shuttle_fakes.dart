import 'package:schedule_checker/data/shuttle_alarm_repository.dart';
import 'package:schedule_checker/models/shuttle_schedule.dart';
import 'package:schedule_checker/services/bus_alarm_scheduler.dart';

class MemoryShuttleAlarmStore implements ShuttleAlarmStore {
  Map<String, DateTime> alarms = {};

  @override
  Future<Map<String, DateTime>> load() async => Map.of(alarms);

  @override
  Future<void> save(Map<String, DateTime> alarms) async {
    this.alarms = Map.of(alarms);
  }
}

class ScheduledAlarm {
  ScheduledAlarm(this.trip, this.scheduledAt);

  final ShuttleTrip trip;
  final DateTime scheduledAt;
}

class FakeBusAlarmScheduler implements BusAlarmScheduler {
  BusAlarmPermissionStatus permission = BusAlarmPermissionStatus.granted;
  final Set<String> pending = {};
  final List<ScheduledAlarm> scheduled = [];
  final List<String> cancelled = [];
  Object? scheduleError;
  Object? cancelError;
  Object? pendingError;

  @override
  Future<BusAlarmPermissionStatus> ensurePermissions() async => permission;

  @override
  Future<void> schedule({
    required ShuttleTrip trip,
    required DateTime scheduledAt,
  }) async {
    if (scheduleError != null) throw scheduleError!;
    scheduled.add(ScheduledAlarm(trip, scheduledAt));
    pending.add(trip.id);
  }

  @override
  Future<void> cancel(ShuttleTrip trip) async {
    if (cancelError != null) throw cancelError!;
    cancelled.add(trip.id);
    pending.remove(trip.id);
  }

  @override
  Future<Set<String>> pendingTripIds() async {
    if (pendingError != null) throw pendingError!;
    return Set.of(pending);
  }
}
