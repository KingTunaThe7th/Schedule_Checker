import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_checker/models/day_shift.dart';
import 'package:schedule_checker/models/employee.dart';
import 'package:schedule_checker/models/employee_comparison.dart';
import 'package:schedule_checker/models/roster.dart';

Roster buildRoster({int month = 12, int year = 2026}) => Roster(
  month: month,
  year: year,
  fileName: 'roster.pdf',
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
        6: DayShift.parse(6, '07:30-16:00'),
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
        // Day 6 is missing on purpose.
      },
    ),
  ],
);

EmployeeComparison buildComparison({int month = 12, int year = 2026}) {
  final roster = buildRoster(month: month, year: year);
  return EmployeeComparison.build(
    roster: roster,
    left: roster.employees[0],
    right: roster.employees[1],
  );
}

void main() {
  group('comparison status per day', () {
    final comparison = buildComparison();

    test('identical shifts match', () {
      expect(comparison.days[0].status, ComparisonStatus.sameShift);
      expect(comparison.days[0].matches, isTrue);
      expect(comparison.days[0].isDifference, isFalse);
      // Stand-by is compared by its range too.
      expect(comparison.days[2].status, ComparisonStatus.sameShift);
    });

    test('both off is a match but reported separately', () {
      expect(comparison.days[1].status, ComparisonStatus.bothOff);
      expect(comparison.days[1].matches, isTrue);
      expect(comparison.bothOffCount, 1);
    });

    test('different working hours are a difference', () {
      expect(comparison.days[3].status, ComparisonStatus.differentShift);
      expect(comparison.days[3].matches, isFalse);
      expect(comparison.days[3].isDifference, isTrue);
    });

    test('one employee off and the other working', () {
      expect(comparison.days[4].status, ComparisonStatus.rightWorksLeftOff);
      expect(comparison.days[4].isDifference, isTrue);
    });

    test('missing cells are treated as no shift', () {
      // Left works on day 6, the right employee has no cell at all.
      expect(comparison.days[5].status, ComparisonStatus.leftWorksRightOff);
      expect(comparison.days[5].isDifference, isTrue);
    });

    test('two missing cells are ignored rather than counted as a difference', () {
      final roster = buildRoster();
      final comparison = EmployeeComparison.build(
        roster: roster,
        left: roster.employees[0],
        right: roster.employees[1],
      );
      // Day 7..31: neither employee has a cell (partial test roster).
      final daySeven = comparison.days[6];
      expect(daySeven.status, ComparisonStatus.bothMissing);
      expect(daySeven.matches, isFalse);
      expect(daySeven.isDifference, isFalse);
      expect(comparison.missingCount, 31 - 6);
    });
  });

  group('summary counters', () {
    final comparison = buildComparison();

    test('counts each status', () {
      expect(comparison.days.length, 31);
      expect(comparison.identicalCount, 2);
      expect(comparison.bothOffCount, 1);
      expect(comparison.differentShiftCount, 1);
      expect(comparison.leftOnlyCount, 1);
      expect(comparison.rightOnlyCount, 1);
      expect(comparison.matchesCount, 3);
      expect(comparison.differenceCount, 3);
      expect(comparison.hasDifferences, isTrue);
      expect(comparison.matchingDays.length, 3);
      expect(comparison.differingDays.length, 3);
    });

    test('sums scheduled hours and their difference', () {
      expect(comparison.leftHours, closeTo(34.5, 0.001));
      expect(comparison.rightHours, closeTo(35, 0.001));
      expect(comparison.hoursDifference, closeTo(-0.5, 0.001));
    });
  });

  group('month length', () {
    test('uses the roster month instead of a fixed 31 days', () {
      final comparison = buildComparison(month: 2, year: 2026);
      expect(comparison.days.length, 28);
      expect(comparison.days.last.day, 28);
    });

    test('no differences when the two employees are identical', () {
      final roster = buildRoster();
      final comparison = EmployeeComparison.build(
        roster: roster,
        left: roster.employees[0],
        right: roster.employees[0],
      );
      expect(comparison.differenceCount, 0);
      expect(comparison.hasDifferences, isFalse);
      expect(comparison.matchesCount, 6);
    });
  });
}
