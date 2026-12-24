import 'package:timezone/timezone.dart' as tz;

/// The two directions listed on the company shuttle schedule.
enum ShuttleRoute {
  pnhToKti(label: 'PNH → KTI', pdfLabel: 'PPIA → TIA', supportsAlarm: true),
  ktiToPnh(label: 'KTI → PNH', pdfLabel: 'TIA → PPIA', supportsAlarm: false);

  const ShuttleRoute({
    required this.label,
    required this.pdfLabel,
    required this.supportsAlarm,
  });

  final String label;
  final String pdfLabel;
  final bool supportsAlarm;
}

/// The shuttle schedule is always expressed in Cambodia local time.
const String shuttleTimeZoneName = 'Asia/Phnom_Penh';

/// Alarms are always two hours before departure.
const int shuttleAlarmLeadMinutes = 120;

/// One scheduled departure and its estimated arrival.
class ShuttleTrip {
  const ShuttleTrip({
    required this.id,
    required this.route,
    required this.number,
    required this.departureMinutes,
    required this.arrivalMinutes,
  });

  final String id;
  final ShuttleRoute route;
  final int number;

  /// Minutes since midnight, schedule local time.
  final int departureMinutes;

  /// Minutes since midnight, schedule local time. Can be lower than
  /// [departureMinutes] for trips that arrive after midnight.
  final int arrivalMinutes;

  String get departureLabel => formatMinutesOfDay(departureMinutes);
  String get arrivalLabel => formatMinutesOfDay(arrivalMinutes);

  /// Alarm time in minutes since midnight, or `null` for routes that do not
  /// support alarms (KTI → PNH).
  int? get alarmMinutes {
    if (!route.supportsAlarm) return null;
    return departureMinutes - shuttleAlarmLeadMinutes;
  }

  String? get alarmLabel {
    final minutes = alarmMinutes;
    return minutes == null ? null : formatMinutesOfDay(minutes);
  }
}

String formatMinutesOfDay(int minutes) {
  final normalized = ((minutes % 1440) + 1440) % 1440;
  final hour = (normalized ~/ 60).toString().padLeft(2, '0');
  final minute = (normalized % 60).toString().padLeft(2, '0');
  return '$hour:$minute';
}

int _minutes(int hour, int minute) => hour * 60 + minute;

ShuttleTrip _pnhTrip(int number, int departure, int arrival) => ShuttleTrip(
  id: 'pnh-kti-${number.toString().padLeft(2, '0')}',
  route: ShuttleRoute.pnhToKti,
  number: number,
  departureMinutes: departure,
  arrivalMinutes: arrival,
);

ShuttleTrip _ktiTrip(int number, int departure, int arrival) => ShuttleTrip(
  id: 'kti-pnh-${number.toString().padLeft(2, '0')}',
  route: ShuttleRoute.ktiToPnh,
  number: number,
  departureMinutes: departure,
  arrivalMinutes: arrival,
);

/// Schedule source: `COMPANY_SHUTTLE -Schedule-update-09Oct.pdf`.
/// The PDF leaves the number blank on the 21:00 PPIA → TIA row; it is kept as
/// trip 21 so the alarm has a stable identifier.
const String shuttleScheduleUpdatedLabel = '09 October 2025';

final List<ShuttleTrip> pnhToKtiTrips = List.unmodifiable([
  _pnhTrip(1, _minutes(3, 30), _minutes(4, 15)),
  _pnhTrip(2, _minutes(4, 0), _minutes(4, 45)),
  _pnhTrip(3, _minutes(4, 30), _minutes(5, 15)),
  _pnhTrip(4, _minutes(5, 0), _minutes(5, 45)),
  _pnhTrip(5, _minutes(5, 30), _minutes(6, 15)),
  _pnhTrip(6, _minutes(6, 0), _minutes(6, 45)),
  _pnhTrip(7, _minutes(7, 0), _minutes(7, 45)),
  _pnhTrip(8, _minutes(8, 0), _minutes(8, 45)),
  _pnhTrip(9, _minutes(9, 0), _minutes(9, 45)),
  _pnhTrip(10, _minutes(10, 0), _minutes(10, 45)),
  _pnhTrip(11, _minutes(11, 0), _minutes(11, 45)),
  _pnhTrip(12, _minutes(12, 0), _minutes(12, 45)),
  _pnhTrip(13, _minutes(13, 0), _minutes(13, 45)),
  _pnhTrip(14, _minutes(14, 0), _minutes(14, 45)),
  _pnhTrip(15, _minutes(14, 30), _minutes(15, 15)),
  _pnhTrip(16, _minutes(15, 0), _minutes(15, 45)),
  _pnhTrip(17, _minutes(16, 0), _minutes(16, 45)),
  _pnhTrip(18, _minutes(17, 0), _minutes(17, 45)),
  _pnhTrip(19, _minutes(18, 0), _minutes(18, 45)),
  _pnhTrip(20, _minutes(20, 0), _minutes(20, 45)),
  _pnhTrip(21, _minutes(21, 0), _minutes(21, 45)),
]);

final List<ShuttleTrip> ktiToPnhTrips = List.unmodifiable([
  _ktiTrip(1, _minutes(5, 15), _minutes(6, 0)),
  _ktiTrip(2, _minutes(6, 15), _minutes(7, 0)),
  _ktiTrip(3, _minutes(7, 15), _minutes(8, 0)),
  _ktiTrip(4, _minutes(8, 15), _minutes(9, 0)),
  _ktiTrip(5, _minutes(11, 15), _minutes(12, 0)),
  _ktiTrip(6, _minutes(11, 45), _minutes(12, 30)),
  _ktiTrip(7, _minutes(12, 15), _minutes(13, 0)),
  _ktiTrip(8, _minutes(12, 45), _minutes(13, 30)),
  _ktiTrip(9, _minutes(13, 15), _minutes(14, 0)),
  _ktiTrip(10, _minutes(14, 15), _minutes(15, 0)),
  _ktiTrip(11, _minutes(15, 15), _minutes(16, 0)),
  _ktiTrip(12, _minutes(16, 15), _minutes(17, 0)),
  _ktiTrip(13, _minutes(17, 15), _minutes(18, 0)),
  _ktiTrip(14, _minutes(18, 15), _minutes(19, 0)),
  _ktiTrip(15, _minutes(19, 15), _minutes(20, 0)),
  _ktiTrip(16, _minutes(19, 45), _minutes(20, 30)),
  _ktiTrip(17, _minutes(20, 15), _minutes(21, 0)),
  _ktiTrip(18, _minutes(21, 15), _minutes(22, 0)),
  _ktiTrip(19, _minutes(22, 15), _minutes(23, 0)),
  _ktiTrip(20, _minutes(23, 15), _minutes(0, 0)),
  _ktiTrip(21, _minutes(23, 45), _minutes(0, 30)),
  _ktiTrip(22, _minutes(0, 15), _minutes(1, 0)),
  _ktiTrip(23, _minutes(0, 45), _minutes(1, 30)),
  _ktiTrip(24, _minutes(1, 15), _minutes(2, 0)),
  _ktiTrip(25, _minutes(1, 45), _minutes(2, 30)),
]);

final List<ShuttleTrip> companyShuttleTrips = List.unmodifiable([
  ...pnhToKtiTrips,
  ...ktiToPnhTrips,
]);

List<ShuttleTrip> shuttleTripsFor(ShuttleRoute route) => switch (route) {
  ShuttleRoute.pnhToKti => pnhToKtiTrips,
  ShuttleRoute.ktiToPnh => ktiToPnhTrips,
};

ShuttleTrip? shuttleTripById(String id) {
  for (final trip in companyShuttleTrips) {
    if (trip.id == id) return trip;
  }
  return null;
}

/// Returns the next one-shot alarm instant for [trip]: later today if the
/// alarm time is still ahead in [now]'s location, otherwise tomorrow.
///
/// Returns `null` for routes without alarm support.
tz.TZDateTime? nextAlarmOccurrence(ShuttleTrip trip, tz.TZDateTime now) {
  final minutes = trip.alarmMinutes;
  if (minutes == null) return null;
  final location = now.location;
  final hour = minutes ~/ 60;
  final minute = minutes % 60;
  var candidate = tz.TZDateTime(
    location,
    now.year,
    now.month,
    now.day,
    hour,
    minute,
  );
  if (!candidate.isAfter(now)) {
    candidate = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day + 1,
      hour,
      minute,
    );
  }
  return candidate;
}
