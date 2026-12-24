import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/shuttle_alarm_repository.dart';
import '../models/shuttle_schedule.dart';
import '../services/bus_alarm_scheduler.dart';

typedef ShuttleClock = tz.TZDateTime Function();

/// Owns the enabled one-shot shuttle alarms and keeps them in sync with the
/// Android notification scheduler and local storage.
class ShuttleAlarmController extends ChangeNotifier {
  ShuttleAlarmController(
    this._store,
    this._scheduler, {
    tz.Location? location,
    ShuttleClock? now,
    this.autoScheduleExpiry = true,
  }) : _location = location ?? tz.getLocation(shuttleTimeZoneName),
       _clock = now;

  static const String notificationsDeniedMessage =
      'Notifications are blocked. Allow notifications for this app, then try '
      'again.';
  static const String exactAlarmsDeniedMessage =
      'Exact alarms are blocked. Allow "Alarms & reminders" for this app, then '
      'try again.';
  static const String unavailableMessage =
      'Alarms are not available on this device.';
  static const String cancelFailedMessage =
      'Could not cancel this alarm. Please try again.';
  static const String scheduleFailedMessage =
      'Could not schedule this alarm. Please try again.';
  static const String saveFailedMessage =
      'Could not save this alarm. Please try again.';
  static const String unsupportedRouteMessage =
      'Alarms are only available for PNH → KTI trips.';

  final ShuttleAlarmStore _store;
  final BusAlarmScheduler _scheduler;
  final tz.Location _location;
  final ShuttleClock? _clock;

  /// Disabled in tests that do not want a long-lived timer in the fake async
  /// zone; production always expires alarms on time.
  final bool autoScheduleExpiry;

  final Map<String, DateTime> _pending = {};
  final Set<String> _busyTripIds = {};
  Timer? _expiryTimer;
  bool _bootstrapped = false;
  bool _disposed = false;

  bool get isBootstrapped => _bootstrapped;

  int get activeAlarmCount => _pending.length;

  Set<String> get activeTripIds => Set.unmodifiable(_pending.keys);

  tz.TZDateTime _currentTime() =>
      _clock?.call() ?? tz.TZDateTime.now(_location);

  bool isEnabled(ShuttleTrip trip) => _pending.containsKey(trip.id);

  bool isBusy(ShuttleTrip trip) => _busyTripIds.contains(trip.id);

  DateTime? scheduledAtFor(ShuttleTrip trip) => _pending[trip.id];

  /// Human-readable next-occurrence label for an enabled alarm, e.g.
  /// `Today, 08:00` or `Tomorrow, 08:00`.
  String? nextRunLabel(ShuttleTrip trip) {
    final scheduled = _pending[trip.id];
    if (scheduled == null) return null;
    final at = tz.TZDateTime.from(scheduled, _location);
    final now = _currentTime();
    final today = tz.TZDateTime(_location, now.year, now.month, now.day);
    final tomorrow = tz.TZDateTime(_location, now.year, now.month, now.day + 1);
    final dayLabel = _sameDate(at, today)
        ? 'Today'
        : _sameDate(at, tomorrow)
        ? 'Tomorrow'
        : '${at.day.toString().padLeft(2, '0')}/'
              '${at.month.toString().padLeft(2, '0')}';
    final minutes = at.hour * 60 + at.minute;
    return '$dayLabel, ${formatMinutesOfDay(minutes)}';
  }

  Future<void> bootstrap() async {
    try {
      final now = _currentTime().toUtc();
      final loaded = await _store.load();
      _pending
        ..clear()
        ..addEntries(
          loaded.entries.where(
            (entry) =>
                entry.value.isAfter(now) &&
                shuttleTripById(entry.key)?.alarmMinutes != null,
          ),
        );
      try {
        final pendingIds = await _scheduler.pendingTripIds();
        _pending.removeWhere((tripId, _) => !pendingIds.contains(tripId));
      } catch (_) {
        // Keep time-valid entries if the OS pending list is unavailable.
      }
      await _store.save(_pending);
      _scheduleExpiryTimer();
    } catch (_) {
      _pending.clear();
    } finally {
      _bootstrapped = true;
      _notify();
    }
  }

  /// Drops alarms that already fired and ones the OS no longer has pending.
  /// Call when the app resumes, in case a notification fired in background.
  Future<void> reconcilePending() async {
    final now = _currentTime().toUtc();
    final before = Map<String, DateTime>.of(_pending);
    _pending.removeWhere((tripId, at) => !at.isAfter(now));
    try {
      final pendingIds = await _scheduler.pendingTripIds();
      _pending.removeWhere((tripId, _) => !pendingIds.contains(tripId));
    } catch (_) {
      // Time-based cleanup above is still valid.
    }
    _scheduleExpiryTimer();
    if (!mapEquals(before, _pending)) {
      try {
        await _store.save(_pending);
      } catch (_) {
        // The next successful toggle or launch will retry persistence.
      }
      _notify();
    }
  }

  /// Enables or disables the alarm for [trip]. Returns an error message when
  /// the change could not be applied, otherwise `null`.
  Future<String?> setAlarm(ShuttleTrip trip, bool enabled) async {
    if (trip.alarmMinutes == null) return unsupportedRouteMessage;
    if (_busyTripIds.contains(trip.id)) return null;

    _busyTripIds.add(trip.id);
    _notify();
    try {
      if (!enabled) {
        try {
          await _scheduler.cancel(trip);
        } catch (_) {
          return cancelFailedMessage;
        }
        _pending.remove(trip.id);
        try {
          await _store.save(_pending);
        } catch (_) {
          return saveFailedMessage;
        }
        _scheduleExpiryTimer();
        return null;
      }

      final permission = await _scheduler.ensurePermissions();
      switch (permission) {
        case BusAlarmPermissionStatus.granted:
          break;
        case BusAlarmPermissionStatus.notificationsDenied:
          return notificationsDeniedMessage;
        case BusAlarmPermissionStatus.exactAlarmsDenied:
          return exactAlarmsDeniedMessage;
        case BusAlarmPermissionStatus.unavailable:
          return unavailableMessage;
      }

      final scheduled = nextAlarmOccurrence(trip, _currentTime());
      if (scheduled == null) return unsupportedRouteMessage;
      try {
        await _scheduler.schedule(trip: trip, scheduledAt: scheduled);
      } catch (_) {
        return scheduleFailedMessage;
      }

      _pending[trip.id] = scheduled.toUtc();
      try {
        await _store.save(_pending);
      } catch (_) {
        _pending.remove(trip.id);
        try {
          await _scheduler.cancel(trip);
        } catch (_) {
          // Nothing more we can do; the toggle stays off.
        }
        return saveFailedMessage;
      }
      _scheduleExpiryTimer();
      return null;
    } finally {
      _busyTripIds.remove(trip.id);
      _notify();
    }
  }

  void _scheduleExpiryTimer() {
    _expiryTimer?.cancel();
    _expiryTimer = null;
    if (!autoScheduleExpiry || _pending.isEmpty) return;

    final now = _currentTime().toUtc();
    DateTime? earliest;
    for (final at in _pending.values) {
      if (!at.isAfter(now)) continue;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    if (earliest == null) return;

    final delay = earliest.difference(now) + const Duration(milliseconds: 500);
    _expiryTimer = Timer(delay, () {
      unawaited(reconcilePending());
    });
  }

  static bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _expiryTimer?.cancel();
    super.dispose();
  }
}
