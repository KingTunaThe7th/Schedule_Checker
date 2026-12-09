import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_checker/models/day_shift.dart';
import 'package:schedule_checker/models/employee.dart';
import 'package:schedule_checker/models/roster.dart';
import 'package:schedule_checker/models/shift_kind.dart';

Roster buildRoster() => Roster(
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

void main() {
  group('Roster JSON round trip (Hive persistence)', () {
    test('keeps every field', () {
      final original = buildRoster();
      final restored = Roster.fromJson(original.toJson());

      expect(restored.month, 12);
      expect(restored.year, 2026);
      expect(restored.fileName, 'roster.pdf');
      expect(restored.importedAt, original.importedAt);
      expect(restored.employeeCount, 2);

      final kitMeng = restored.sortedEmployees.first;
      expect(kitMeng.number, '1');
      expect(kitMeng.name, 'Kit Meng');
      expect(kitMeng.payrollNo, '12270');
      expect(kitMeng.hoursCurrent, 193);
      expect(kitMeng.hoursYtd, 2288);
      expect(kitMeng.shifts.length, 4);
      expect(kitMeng.shifts[4]!.kind, ShiftKind.standby);
      expect(kitMeng.shifts[4]!.startMinutes, 22 * 60);
      expect(kitMeng.shifts[3]!.kind, ShiftKind.training);
      expect(kitMeng.shifts[2]!.kind, ShiftKind.dayOff);
    });

    test('keeps the selection helpers working', () {
      final restored = Roster.fromJson(buildRoster().toJson());
      expect(restored.byPayrollNo('11897')?.name, 'Muong Vannak');
      expect(restored.byNumber('2')?.name, 'Muong Vannak');
      expect(restored.byPayrollNo('nope'), isNull);
    });
  });

  group('summary counters', () {
    test('counts each kind and totals scheduled hours', () {
      final kitMeng = buildRoster().sortedEmployees.first;
      expect(kitMeng.workDays, 1); // 16:00-00:00
      expect(kitMeng.dayOffCount, 1);
      expect(kitMeng.trainingCount, 1);
      expect(kitMeng.standbyCount, 1);
      expect(kitMeng.totalScheduledHours, 8 + 9);
    });

    test('menu label exposes all three identifiers', () {
      final kitMeng = buildRoster().sortedEmployees.first;
      expect(kitMeng.menuLabel, '1 · Kit Meng · #12270');
      expect(kitMeng.matches('12270'), isTrue);
      expect(kitMeng.matches('kit'), isTrue);
    });
  });
}
