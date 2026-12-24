import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_checker/models/shift_kind.dart';
import 'package:schedule_checker/parsing/roster_parser.dart';
import 'package:schedule_checker/parsing/text_chunk.dart';

/// The bundled sample PDF (`assets/sample_roster.pdf`) is generated with the
/// same layout rules as the real roster, including cells that wrap over two
/// lines - this guards the parser against layout variations.
PageTextChunks loadSamplePage(int pageNumber) {
  final file = File('test/fixtures/sample_page$pageNumber.json');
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
  final pages = [1, 2].map(loadSamplePage).toList();
  final roster = const RosterParser().parse(
    pages,
    fileName: 'sample_roster.pdf',
  );

  test('reads the sample month header', () {
    expect(roster.month, 1);
    expect(roster.year, 2027);
    expect(roster.monthLabel, 'January 2027');
    expect(roster.daysInMonth, 31);
  });

  test('reads all six sample employees', () {
    expect(roster.employeeCount, 6);
    expect(
      roster.sortedEmployees.map((employee) => employee.payrollNo).toList(),
      ['90001', '90002', '90003', '90004', '90005', '90006'],
    );
    expect(roster.sortedEmployees.first.name, 'Sokha Demo');
  });

  test('rejoins every wrapped cell', () {
    for (final employee in roster.employees) {
      expect(employee.shifts.length, 31, reason: employee.name);
      for (final shift in employee.shifts.values) {
        expect(
          RegExp(r'^\d{1,2}:\d{2}-\d{1,2}:\d{2}$').hasMatch(shift.raw) ||
              shift.raw == 'Day Off' ||
              shift.raw == 'TRN',
          isTrue,
          reason:
              'Unexpected cell "${shift.raw}" '
              'for ${employee.name} day ${shift.day}',
        );
      }
    }
  });

  test('finds the stand-by night shifts in the sample', () {
    final standby = roster.employees
        .expand((employee) => employee.shifts.values)
        .where((shift) => shift.kind == ShiftKind.standby)
        .toList();
    expect(standby, isNotEmpty);
    const expectedDurations = {'22:00-07:00': '9h', '23:00-07:00': '8h'};
    expect(
      standby.every(
        (shift) => shift.durationLabel == expectedDurations[shift.raw],
      ),
      isTrue,
    );
    expect(
      standby.map((shift) => shift.raw).every(expectedDurations.containsKey),
      isTrue,
    );
  });
}
