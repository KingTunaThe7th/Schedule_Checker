import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_checker/models/day_shift.dart';
import 'package:schedule_checker/models/shift_kind.dart';

int minutes(int hour, [int minute = 0]) => hour * 60 + minute;

void main() {
  group('cell normalisation', () {
    test('rejoins a time range wrapped over two lines', () {
      expect(DayShift.normalizeRaw('16:00- 00:00'), '16:00-00:00');
      expect(DayShift.normalizeRaw('16:00 -\n00:00'), '16:00-00:00');
      expect(DayShift.normalizeRaw('  Day   Off '), 'Day Off');
      expect(DayShift.normalizeRaw('TRN'), 'TRN');
    });
  });

  group('stand-by detection', () {
    test('22:00-07:00 is stand-by', () {
      expect(
        DayShift.classifyRange(minutes(22), minutes(7)),
        ShiftKind.standby,
      );
    });

    test('23:00-07:00 is stand-by', () {
      expect(
        DayShift.classifyRange(minutes(23), minutes(7)),
        ShiftKind.standby,
      );
    });

    test('22:30-06:30 is stand-by', () {
      expect(
        DayShift.classifyRange(minutes(22, 30), minutes(6, 30)),
        ShiftKind.standby,
      );
    });

    test('a 21:00 start is not stand-by', () {
      expect(DayShift.classifyRange(minutes(21), minutes(7)), ShiftKind.work);
    });

    test('evening shifts that cross midnight stay normal work', () {
      expect(DayShift.classifyRange(minutes(15, 30), 0), ShiftKind.work);
      expect(DayShift.classifyRange(minutes(18), minutes(2)), ShiftKind.work);
      expect(DayShift.classifyRange(minutes(19), minutes(2)), ShiftKind.work);
    });

    test('day shifts are normal work', () {
      expect(
        DayShift.classifyRange(minutes(5, 30), minutes(14)),
        ShiftKind.work,
      );
      expect(
        DayShift.classifyRange(minutes(7, 30), minutes(16)),
        ShiftKind.work,
      );
    });
  });

  group('text cells', () {
    test('Day Off variants', () {
      expect(DayShift.classifyText('Day Off'), ShiftKind.dayOff);
      expect(DayShift.classifyText('DAY OFF'), ShiftKind.dayOff);
      expect(DayShift.classifyText('off'), ShiftKind.dayOff);
    });

    test('training is its own kind', () {
      expect(DayShift.classifyText('TRN'), ShiftKind.training);
    });

    test('empty and unknown values are never dropped silently', () {
      expect(DayShift.classifyText(''), ShiftKind.unknown);
      expect(DayShift.classifyText('XYZ'), ShiftKind.unknown);
    });
  });

  group('durations', () {
    test('22:00-07:00 is 9h', () {
      final shift = DayShift.parse(1, '22:00-07:00');
      expect(shift.durationMinutes, 540);
      expect(shift.durationLabel, '9h');
      expect(shift.crossesMidnight, isTrue);
      expect(shift.timeLabel, '22:00 → 07:00 (+1d)');
    });

    test('15:30-00:00 is 8h 30m', () {
      final shift = DayShift.parse(2, '15:30-00:00');
      expect(shift.durationMinutes, 510);
      expect(shift.durationLabel, '8h 30m');
      expect(shift.crossesMidnight, isTrue);
    });

    test('07:30-16:00 is 8h 30m without crossing midnight', () {
      final shift = DayShift.parse(3, '07:30-16:00');
      expect(shift.durationMinutes, 510);
      expect(shift.crossesMidnight, isFalse);
      expect(shift.timeLabel, '07:30 → 16:00');
    });

    test('non-ranged cells have no duration', () {
      expect(DayShift.parse(4, 'Day Off').durationMinutes, isNull);
      expect(DayShift.parse(5, 'TRN').durationLabel, '');
    });
  });
}
