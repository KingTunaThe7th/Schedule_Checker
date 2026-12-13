// Pure-Dart verification of the model layer (no Flutter, no native assets).
//
// Mirrors `test/shift_kind_test.dart` and `test/roster_json_test.dart` so the
// same assertions can run on a machine without a C toolchain:
//
//   dart run tool/verify_models.dart
import 'dart:io';

import 'package:schedule_checker/models/day_shift.dart';
import 'package:schedule_checker/models/employee.dart';
import 'package:schedule_checker/models/employee_comparison.dart';
import 'package:schedule_checker/models/roster.dart';
import 'package:schedule_checker/models/shift_kind.dart';

int _failures = 0;

void check(String label, bool condition, [Object? actual]) {
  if (condition) {
    stdout.writeln('  PASS  $label');
  } else {
    _failures++;
    stdout.writeln('  FAIL  $label${actual == null ? '' : ' -> $actual'}');
  }
}

int at(int hour, [int minute = 0]) => hour * 60 + minute;

void main() {
  stdout.writeln('Cell normalisation');
  check(
    'wrapped range rejoined',
    DayShift.normalizeRaw('16:00- 00:00') == '16:00-00:00',
  );
  check(
    'whitespace collapsed',
    DayShift.normalizeRaw('  Day   Off ') == 'Day Off',
  );

  stdout.writeln('\nStand-by detection');
  check(
    '22:00-07:00 is stand-by',
    DayShift.classifyRange(at(22), at(7)) == ShiftKind.standby,
  );
  check(
    '23:00-07:00 is stand-by',
    DayShift.classifyRange(at(23), at(7)) == ShiftKind.standby,
  );
  check(
    '22:30-06:30 is stand-by',
    DayShift.classifyRange(at(22, 30), at(6, 30)) == ShiftKind.standby,
  );
  check(
    '21:00 start is not stand-by',
    DayShift.classifyRange(at(21), at(7)) == ShiftKind.work,
  );
  check(
    '15:30-00:00 stays normal work',
    DayShift.classifyRange(at(15, 30), 0) == ShiftKind.work,
  );
  check(
    '18:00-02:00 stays normal work',
    DayShift.classifyRange(at(18), at(2)) == ShiftKind.work,
  );
  check(
    '05:30-14:00 is normal work',
    DayShift.classifyRange(at(5, 30), at(14)) == ShiftKind.work,
  );

  stdout.writeln('\nText cells');
  check('Day Off', DayShift.classifyText('Day Off') == ShiftKind.dayOff);
  check('DAY OFF', DayShift.classifyText('DAY OFF') == ShiftKind.dayOff);
  check('TRN is training', DayShift.classifyText('TRN') == ShiftKind.training);
  check('empty is unknown', DayShift.classifyText('') == ShiftKind.unknown);
  check(
    'garbage is unknown',
    DayShift.classifyText('XYZ') == ShiftKind.unknown,
  );

  stdout.writeln('\nDurations');
  final standby = DayShift.parse(1, '22:00-07:00');
  check(
    '22:00-07:00 = 9h',
    standby.durationLabel == '9h',
    standby.durationLabel,
  );
  check('22:00-07:00 crosses midnight', standby.crossesMidnight);
  check(
    'time label',
    standby.timeLabel == '22:00 → 07:00 (+1d)',
    standby.timeLabel,
  );
  final evening = DayShift.parse(2, '15:30-00:00');
  check(
    '15:30-00:00 = 8h 30m',
    evening.durationLabel == '8h 30m',
    evening.durationLabel,
  );
  final day = DayShift.parse(3, '07:30-16:00');
  check(
    '07:30-16:00 = 8h 30m',
    day.durationLabel == '8h 30m',
    day.durationLabel,
  );
  check('07:30-16:00 does not cross midnight', !day.crossesMidnight);
  check(
    'Day Off has no duration',
    DayShift.parse(4, 'Day Off').durationMinutes == null,
  );

  stdout.writeln('\nJSON round trip (Hive persistence)');
  final original = Roster(
    month: 12,
    year: 2026,
    fileName: 'roster.pdf',
    importedAt: DateTime(2026, 11, 19, 12, 42),
    employees: [
      Employee(
        number: '1',
        name: 'Kit Meng',
        payrollNo: '12270',
        hoursCurrent: 193,
        hoursYtd: 2288,
        shifts: {
          1: DayShift.parse(1, '16:00-00:00'),
          2: DayShift.parse(2, 'Day Off'),
          3: DayShift.parse(3, 'TRN'),
          4: DayShift.parse(4, '22:00-07:00'),
        },
      ),
      Employee(
        number: '2',
        name: 'Muong Vannak',
        payrollNo: '11897',
        shifts: {
          1: DayShift.parse(1, 'Day Off'),
          2: DayShift.parse(2, '09:30-17:00'),
        },
      ),
    ],
  );
  final restored = Roster.fromJson(original.toJson());
  check('month/year', restored.month == 12 && restored.year == 2026);
  check('file name', restored.fileName == 'roster.pdf');
  check('import timestamp', restored.importedAt == original.importedAt);
  check('employee count', restored.employeeCount == 2, restored.employeeCount);
  final kit = restored.sortedEmployees.first;
  check(
    'identity',
    kit.number == '1' && kit.name == 'Kit Meng' && kit.payrollNo == '12270',
  );
  check('totals kept', kit.hoursCurrent == 193 && kit.hoursYtd == 2288);
  check('stand-by survives JSON', kit.shifts[4]!.kind == ShiftKind.standby);
  check('training survives JSON', kit.shifts[3]!.kind == ShiftKind.training);
  check(
    'sorted by serial',
    restored.sortedEmployees.map((e) => e.number).join(',') == '1,2',
  );
  check(
    'lookup by payroll',
    restored.byPayrollNo('11897')?.name == 'Muong Vannak',
  );
  check('lookup by number', restored.byNumber('2')?.name == 'Muong Vannak');

  stdout.writeln('\nSummaries and search');
  check('work days', kit.workDays == 1, kit.workDays);
  check('day off count', kit.dayOffCount == 1, kit.dayOffCount);
  check('stand-by count', kit.standbyCount == 1, kit.standbyCount);
  check('training count', kit.trainingCount == 1, kit.trainingCount);
  check(
    'scheduled hours',
    kit.totalScheduledHours == 17,
    kit.totalScheduledHours,
  );
  check('menu label', kit.menuLabel == '1 · Kit Meng · #12270', kit.menuLabel);
  check('search by name', kit.matches('kit'));
  check('search by payroll', kit.matches('12270'));
  check('search rejects', !kit.matches('zzz'));

  stdout.writeln('\nEmployee comparison');
  final comparisonRoster = Roster(
    month: 12,
    year: 2026,
    fileName: 'compare.pdf',
    importedAt: DateTime(2026, 11, 19),
    employees: [
      Employee(
        number: '1',
        name: 'Kit Meng',
        payrollNo: '12270',
        shifts: {
          1: DayShift.parse(1, '07:30-16:00'),
          2: DayShift.parse(2, 'Day Off'),
          3: DayShift.parse(3, '22:00-07:00'),
          4: DayShift.parse(4, '07:30-16:00'),
          5: DayShift.parse(5, 'Day Off'),
        },
      ),
      Employee(
        number: '2',
        name: 'Muong Vannak',
        payrollNo: '11897',
        shifts: {
          1: DayShift.parse(1, '07:30-16:00'),
          2: DayShift.parse(2, 'Day Off'),
          3: DayShift.parse(3, '22:00-07:00'),
          4: DayShift.parse(4, '08:00-17:00'),
          5: DayShift.parse(5, '07:30-16:00'),
        },
      ),
    ],
  );
  final comparison = EmployeeComparison.build(
    roster: comparisonRoster,
    left: comparisonRoster.employees[0],
    right: comparisonRoster.employees[1],
  );
  check('one row per day', comparison.days.length == 31);
  check('identical shifts', comparison.identicalCount == 2);
  check('both off', comparison.bothOffCount == 1);
  check('different hours', comparison.differentShiftCount == 1);
  check('only A works', comparison.leftOnlyCount == 0);
  check('only B works', comparison.rightOnlyCount == 1);
  check('missing days ignored', comparison.missingCount == 26);
  check('matches total', comparison.matchesCount == 3);
  check('differing total', comparison.differenceCount == 2);
  check('scheduled hours', comparison.leftHours == 26 && comparison.rightHours == 35);
  check('hours delta', comparison.hoursDifference == -9);
  check(
    'status classification',
    EmployeeComparison.statusFor(
          DayShift.parse(1, 'Day Off'),
          DayShift.parse(1, 'TRN'),
        ) ==
        ComparisonStatus.rightWorksLeftOff,
  );

  stdout.writeln('');
  if (_failures == 0) {
    stdout.writeln('ALL MODEL CHECKS PASSED');
  } else {
    stderr.writeln('$_failures CHECK(S) FAILED');
    exit(1);
  }
}
