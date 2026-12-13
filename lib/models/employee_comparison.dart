import 'day_shift.dart';
import 'employee.dart';
import 'roster.dart';
import 'shift_kind.dart';

/// How the two employees' cells compare on one day of the month.
enum ComparisonStatus {
  /// Both employees work the same shift (same category and same times).
  sameShift,

  /// Both employees are off.
  bothOff,

  /// Both employees work, but the times or the category differ.
  differentShift,

  /// The left employee works while the right one is off or has no shift.
  leftWorksRightOff,

  /// The right employee works while the left one is off or has no shift.
  rightWorksLeftOff,

  /// Neither employee has a cell for this day (only possible for a partial
  /// roster, since a valid row has 28..31 entries).
  bothMissing;

  String get label => switch (this) {
    ComparisonStatus.sameShift => 'Same shift',
    ComparisonStatus.bothOff => 'Both off',
    ComparisonStatus.differentShift => 'Different shifts',
    ComparisonStatus.leftWorksRightOff => 'Only left scheduled',
    ComparisonStatus.rightWorksLeftOff => 'Only right scheduled',
    ComparisonStatus.bothMissing => 'No shift for either',
  };
}

/// One day of a side-by-side comparison.
class ComparisonDay {
  const ComparisonDay({
    required this.day,
    required this.left,
    required this.right,
    required this.status,
  });

  final int day;
  final DayShift? left;
  final DayShift? right;
  final ComparisonStatus status;

  /// A real match: the same shift or a day off for both.
  bool get matches =>
      status == ComparisonStatus.sameShift || status == ComparisonStatus.bothOff;

  /// True when the day should be counted as a difference. A day for which
  /// neither employee has a cell is ignored rather than reported as a mismatch.
  bool get isDifference =>
      !matches && status != ComparisonStatus.bothMissing;
}

/// Side-by-side comparison of two employees of the same [Roster].
///
/// Pure Dart (no Flutter imports) so the rules can be unit tested and reused by
/// any front-end. The web build mirrors these rules in `web_app/app.js`.
class EmployeeComparison {
  const EmployeeComparison({
    required this.roster,
    required this.left,
    required this.right,
    required this.days,
  });

  /// Builds one [ComparisonDay] per day of [roster]'s month.
  factory EmployeeComparison.build({
    required Roster roster,
    required Employee left,
    required Employee right,
  }) {
    final days = <ComparisonDay>[];
    for (var day = 1; day <= roster.daysInMonth; day++) {
      final leftShift = left.shifts[day];
      final rightShift = right.shifts[day];
      days.add(
        ComparisonDay(
          day: day,
          left: leftShift,
          right: rightShift,
          status: statusFor(leftShift, rightShift),
        ),
      );
    }
    return EmployeeComparison(
      roster: roster,
      left: left,
      right: right,
      days: days,
    );
  }

  final Roster roster;
  final Employee left;
  final Employee right;

  /// Every day of the month, in calendar order.
  final List<ComparisonDay> days;

  /// Classifies one pair of cells.
  ///
  /// A missing cell is treated as "no shift", so a missing day only becomes a
  /// difference when the other employee actually works.
  static ComparisonStatus statusFor(DayShift? left, DayShift? right) {
    if (left == null && right == null) return ComparisonStatus.bothMissing;

    final leftOff = left == null || left.kind == ShiftKind.dayOff;
    final rightOff = right == null || right.kind == ShiftKind.dayOff;
    if (leftOff && rightOff) return ComparisonStatus.bothOff;
    if (leftOff) return ComparisonStatus.rightWorksLeftOff;
    if (rightOff) return ComparisonStatus.leftWorksRightOff;

    return _sameShift(left!, right!)
        ? ComparisonStatus.sameShift
        : ComparisonStatus.differentShift;
  }

  /// Same category **and** same range. Non-ranged cells (`Day Off`, `TRN`)
  /// compare by their normalised text.
  static bool _sameShift(DayShift left, DayShift right) {
    if (left.kind != right.kind) return false;
    if (left.hasRange && right.hasRange) {
      return left.startMinutes == right.startMinutes &&
          left.endMinutes == right.endMinutes;
    }
    return left.raw.trim().toLowerCase() == right.raw.trim().toLowerCase();
  }

  /// Days on which both employees have exactly the same shift.
  int get identicalCount => _count(ComparisonStatus.sameShift);

  /// Days off for both employees.
  int get bothOffCount => _count(ComparisonStatus.bothOff);

  /// Days on which both work but with different times/categories.
  int get differentShiftCount => _count(ComparisonStatus.differentShift);

  /// Days on which only the left employee has a shift.
  int get leftOnlyCount => _count(ComparisonStatus.leftWorksRightOff);

  /// Days on which only the right employee has a shift.
  int get rightOnlyCount => _count(ComparisonStatus.rightWorksLeftOff);

  /// Days with no cell for either employee.
  int get missingCount => _count(ComparisonStatus.bothMissing);

  /// Identical shifts plus days off for both.
  int get matchesCount => identicalCount + bothOffCount;

  /// Days that actually differ (missing-for-both days are ignored).
  int get differenceCount =>
      differentShiftCount + leftOnlyCount + rightOnlyCount;

  bool get hasDifferences => differenceCount > 0;

  double get leftHours => left.totalScheduledHours;

  double get rightHours => right.totalScheduledHours;

  /// Left hours minus right hours; positive means the left employee works more.
  double get hoursDifference => leftHours - rightHours;

  /// Days that are the same (identical shift or both off), for filtering.
  List<ComparisonDay> get matchingDays =>
      days.where((day) => day.matches).toList();

  /// Days that differ (missing-for-both days are ignored), for filtering.
  List<ComparisonDay> get differingDays =>
      days.where((day) => day.isDifference).toList();

  int _count(ComparisonStatus status) =>
      days.where((day) => day.status == status).length;
}
