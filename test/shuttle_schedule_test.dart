import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_checker/models/shuttle_schedule.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  late tz.Location phnomPenh;

  setUpAll(() {
    tz_data.initializeTimeZones();
    phnomPenh = tz.getLocation(shuttleTimeZoneName);
  });

  test('transcribes both PDF tables verbatim', () {
    expect(pnhToKtiTrips, hasLength(21));
    expect(ktiToPnhTrips, hasLength(25));
    expect(companyShuttleTrips, hasLength(46));

    expect(pnhToKtiTrips.map((t) => t.departureLabel), [
      '03:30',
      '04:00',
      '04:30',
      '05:00',
      '05:30',
      '06:00',
      '07:00',
      '08:00',
      '09:00',
      '10:00',
      '11:00',
      '12:00',
      '13:00',
      '14:00',
      '14:30',
      '15:00',
      '16:00',
      '17:00',
      '18:00',
      '20:00',
      '21:00',
    ]);
    expect(pnhToKtiTrips.map((t) => t.arrivalLabel), [
      '04:15',
      '04:45',
      '05:15',
      '05:45',
      '06:15',
      '06:45',
      '07:45',
      '08:45',
      '09:45',
      '10:45',
      '11:45',
      '12:45',
      '13:45',
      '14:45',
      '15:15',
      '15:45',
      '16:45',
      '17:45',
      '18:45',
      '20:45',
      '21:45',
    ]);

    expect(ktiToPnhTrips.map((t) => t.departureLabel), [
      '05:15',
      '06:15',
      '07:15',
      '08:15',
      '11:15',
      '11:45',
      '12:15',
      '12:45',
      '13:15',
      '14:15',
      '15:15',
      '16:15',
      '17:15',
      '18:15',
      '19:15',
      '19:45',
      '20:15',
      '21:15',
      '22:15',
      '23:15',
      '23:45',
      '00:15',
      '00:45',
      '01:15',
      '01:45',
    ]);
    expect(ktiToPnhTrips.map((t) => t.arrivalLabel), [
      '06:00',
      '07:00',
      '08:00',
      '09:00',
      '12:00',
      '12:30',
      '13:00',
      '13:30',
      '14:00',
      '15:00',
      '16:00',
      '17:00',
      '18:00',
      '19:00',
      '20:00',
      '20:30',
      '21:00',
      '22:00',
      '23:00',
      '00:00',
      '00:30',
      '01:00',
      '01:30',
      '02:00',
      '02:30',
    ]);
  });

  test('alarms are exactly two hours before PNH -> KTI departures', () {
    for (final trip in pnhToKtiTrips) {
      expect(trip.alarmMinutes, trip.departureMinutes - 120);
      expect(trip.alarmLabel, isNotNull);
    }
    final first = pnhToKtiTrips.first;
    final tenAm = pnhToKtiTrips.firstWhere((t) => t.departureLabel == '10:00');
    final last = pnhToKtiTrips.last;
    expect(first.alarmLabel, '01:30');
    expect(tenAm.alarmLabel, '08:00');
    expect(last.alarmLabel, '19:00');
    expect(last.number, 21);

    for (final trip in ktiToPnhTrips) {
      expect(trip.alarmMinutes, isNull);
      expect(trip.alarmLabel, isNull);
    }
  });

  test('ids are unique and lookup finds trips', () {
    final ids = companyShuttleTrips.map((t) => t.id).toSet();
    expect(ids, hasLength(companyShuttleTrips.length));
    expect(shuttleTripById('pnh-kti-10')?.departureLabel, '10:00');
    expect(shuttleTripById('kti-pnh-25')?.departureLabel, '01:45');
    expect(shuttleTripById('missing'), isNull);
  });

  test('next alarm is today when still ahead, otherwise tomorrow', () {
    final tenAm = pnhToKtiTrips[9];

    final morning = tz.TZDateTime(phnomPenh, 2026, 12, 24, 7, 0);
    final today = nextAlarmOccurrence(tenAm, morning)!;
    expect(today, tz.TZDateTime(phnomPenh, 2026, 12, 24, 8, 0));

    final exactlyAtAlarm = tz.TZDateTime(phnomPenh, 2026, 12, 24, 8, 0);
    final rolled = nextAlarmOccurrence(tenAm, exactlyAtAlarm)!;
    expect(rolled, tz.TZDateTime(phnomPenh, 2026, 12, 25, 8, 0));

    final afterAlarm = tz.TZDateTime(phnomPenh, 2026, 12, 24, 9, 30);
    final tomorrow = nextAlarmOccurrence(tenAm, afterAlarm)!;
    expect(tomorrow, tz.TZDateTime(phnomPenh, 2026, 12, 25, 8, 0));
  });

  test('reverse route has no next alarm', () {
    final now = tz.TZDateTime(phnomPenh, 2026, 12, 24, 7, 0);
    expect(nextAlarmOccurrence(ktiToPnhTrips.first, now), isNull);
  });
}
