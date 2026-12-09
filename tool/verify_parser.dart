// Pure-Dart end-to-end check of the roster parser against the real PDF geometry
// captured in `test/fixtures/roster_page*.json` (extracted from
// "12. Roster WBA for Dec 2026_Send - signed.pdf").
//
// Run with:  dart run tool/verify_parser.dart
//
// It needs no Flutter bindings and no native libraries, which makes it the
// fastest way to prove the layout algorithm on a machine without an Android
// toolchain.
import 'dart:convert';
import 'dart:io';

import 'package:schedule_checker/models/shift_kind.dart';
import 'package:schedule_checker/parsing/roster_parser.dart';
import 'package:schedule_checker/parsing/text_chunk.dart';

int _failures = 0;

void check(String label, bool condition, [Object? actual]) {
  if (condition) {
    stdout.writeln('  PASS  $label');
  } else {
    _failures++;
    stdout.writeln('  FAIL  $label${actual == null ? '' : ' -> $actual'}');
  }
}

PageTextChunks _loadPage(int pageNumber) {
  final file = File('test/fixtures/roster_page$pageNumber.json');
  if (!file.existsSync()) {
    stderr.writeln('Missing fixture: ${file.path}');
    exit(2);
  }
  final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  final words = (json['words'] as List<dynamic>).cast<List<dynamic>>();
  return PageTextChunks(
    pageNumber: pageNumber,
    width: (json['width'] as num).toDouble(),
    height: (json['height'] as num).toDouble(),
    chunks: [
      for (final word in words)
        TextChunk(
          text: word[4] as String,
          left: (word[0] as num).toDouble(),
          top: (word[1] as num).toDouble(),
          right: (word[2] as num).toDouble(),
          bottom: (word[3] as num).toDouble(),
        ),
    ],
  );
}

void main() {
  final pages = [for (var i = 1; i <= 3; i++) _loadPage(i)];
  stdout.writeln(
    'Loaded ${pages.length} pages with ${pages.fold<int>(0, (sum, p) => sum + p.chunks.length)} text chunks\n',
  );

  final roster = const RosterParser().parse(
    pages,
    fileName: '12. Roster WBA for Dec 2026_Send - signed.pdf',
  );

  stdout.writeln(
    'Parsed: ${roster.monthLabel}, ${roster.employeeCount} employees\n',
  );
  check(
    'month is December 2026',
    roster.month == 12 && roster.year == 2026,
    roster.monthLabel,
  );
  check('44 employees', roster.employeeCount == 44, roster.employeeCount);
  check('31 days in month', roster.daysInMonth == 31, roster.daysInMonth);

  final first = roster.sortedEmployees.first;
  check(
    'first row is employee 1 Kit Meng',
    first.number == '1' &&
        first.name == 'Kit Meng' &&
        first.payrollNo == '12270',
    '${first.number} / ${first.name} / ${first.payrollNo}',
  );
  check(
    'first row has 31 cells',
    first.shifts.length == 31,
    first.shifts.length,
  );
  check(
    'day 1 = 16:00-00:00',
    first.shifts[1]?.raw == '16:00-00:00',
    first.shifts[1]?.raw,
  );
  check(
    'day 2 = Day Off',
    first.shifts[2]?.raw == 'Day Off',
    first.shifts[2]?.raw,
  );
  check('day 17 = TRN', first.shifts[17]?.raw == 'TRN', first.shifts[17]?.raw);
  check(
    'day 23 = Day Off',
    first.shifts[23]?.kind == ShiftKind.dayOff,
    first.shifts[23]?.raw,
  );
  check(
    'day 1 duration is 8h',
    first.shifts[1]?.durationLabel == '8h',
    first.shifts[1]?.durationLabel,
  );
  check(
    'total hours column parsed',
    first.hoursCurrent == 193 && first.hoursYtd == 2288,
    '${first.hoursCurrent}/${first.hoursYtd}',
  );

  final novSina = roster.sortedEmployees.firstWhere(
    (e) => e.payrollNo == '11899',
  );
  check(
    'Nov Sina day 20 is stand-by',
    novSina.shifts[20]?.kind == ShiftKind.standby,
    novSina.shifts[20]?.raw,
  );
  check(
    'Nov Sina day 20 is 9h',
    novSina.shifts[20]?.durationLabel == '9h',
    novSina.shifts[20]?.durationLabel,
  );

  final dayOffCount = roster.employees
      .expand((e) => e.shifts.values)
      .where((s) => s.kind == ShiftKind.dayOff)
      .length;
  final standbyCount = roster.employees
      .expand((e) => e.shifts.values)
      .where((s) => s.kind == ShiftKind.standby)
      .length;
  final unknown = roster.employees
      .expand((e) => e.shifts.values)
      .where((s) => s.kind == ShiftKind.unknown)
      .toList();

  check('285 day-off cells', dayOffCount == 285, dayOffCount);
  check('31 stand-by cells', standbyCount == 31, standbyCount);
  check(
    'no unclassified cells',
    unknown.isEmpty,
    unknown.map((s) => s.raw).toSet(),
  );

  final incomplete = roster.employees
      .where((e) => e.shifts.length != 31)
      .toList();
  check(
    'every employee has 31 cells',
    incomplete.isEmpty,
    incomplete.map((e) => e.name).toList(),
  );

  final payrolls = roster.employees.map((e) => e.payrollNo).toSet();
  check(
    'payroll numbers unique',
    payrolls.length == roster.employeeCount,
    payrolls.length,
  );

  stdout.writeln('');
  stdout.writeln(
    'Sample - ${first.name} (${first.number}) ${first.payrollNo}:',
  );
  for (final shift in first.sortedShifts.take(8)) {
    stdout.writeln(
      '  ${shift.day.toString().padLeft(2)}  ${shift.raw.padRight(12)} ${shift.kind.label}',
    );
  }
  stdout.writeln(
    '  ... total scheduled: ${first.totalScheduledHours.toStringAsFixed(1)}h',
  );

  stdout.writeln('');
  if (_failures == 0) {
    stdout.writeln('ALL CHECKS PASSED');
  } else {
    stderr.writeln('$_failures CHECK(S) FAILED');
    exit(1);
  }
}
