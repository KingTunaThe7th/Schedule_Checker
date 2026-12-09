import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_checker/models/shift_kind.dart';
import 'package:schedule_checker/parsing/roster_parser.dart';
import 'package:schedule_checker/parsing/text_chunk.dart';

/// Loads the word geometry captured from the real roster PDF
/// (`12. Roster WBA for Dec 2026_Send - signed.pdf`).
PageTextChunks loadFixturePage(int pageNumber) {
  final file = File('test/fixtures/roster_page$pageNumber.json');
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
  final pages = [for (var page = 1; page <= 3; page++) loadFixturePage(page)];
  final roster = const RosterParser().parse(
    pages,
    fileName: '12. Roster WBA for Dec 2026_Send - signed.pdf',
  );

  group('reference roster (Dec 2026)', () {
    test('reads the month header', () {
      expect(roster.month, 12);
      expect(roster.year, 2026);
      expect(roster.monthLabel, 'December 2026');
      expect(roster.daysInMonth, 31);
    });

    test('extracts every employee exactly once', () {
      expect(roster.employeeCount, 44);
      expect(
        roster.employees.map((employee) => employee.payrollNo).toSet().length,
        44,
      );
      expect(
        roster.sortedEmployees.map((employee) => employee.number).toList(),
        List.generate(44, (index) => '${index + 1}'),
      );
    });

    test('skips the Acrobat Sign certificate page', () {
      // Page 3 has text but no day header; nothing from it may leak in.
      expect(
        roster.employees.any((employee) => employee.name.contains('SOKHAL')),
        isFalse,
      );
    });

    test('rebuilds the first row cell-by-cell', () {
      final kitMeng = roster.sortedEmployees.first;
      expect(kitMeng.number, '1');
      expect(kitMeng.name, 'Kit Meng');
      expect(kitMeng.payrollNo, '12270');
      expect(kitMeng.shifts.length, 31);
      expect(kitMeng.hoursCurrent, 193);
      expect(kitMeng.hoursYtd, 2288);

      expect(kitMeng.shifts[1]!.raw, '16:00-00:00');
      expect(kitMeng.shifts[2]!.raw, 'Day Off');
      expect(kitMeng.shifts[3]!.raw, '10:00-17:00');
      expect(kitMeng.shifts[17]!.raw, 'TRN');
      expect(kitMeng.shifts[23]!.raw, 'Day Off');
      expect(kitMeng.shifts[31]!.raw, '15:30-00:00');
    });

    test('joins cells that wrap over two lines', () {
      // "16:00-" + "00:00" must become a single range, never "16:00- 00:00".
      for (final employee in roster.employees) {
        for (final shift in employee.shifts.values) {
          expect(shift.raw, isNot(contains('  ')));
          if (shift.raw.contains(':')) {
            expect(
              RegExp(r'^\d{1,2}:\d{2}-\d{1,2}:\d{2}$').hasMatch(shift.raw) ||
                  shift.raw.endsWith('TRN'),
              isTrue,
              reason:
                  'Unexpected cell value "${shift.raw}" '
                  'for ${employee.name} day ${shift.day}',
            );
          }
        }
      }
    });

    test('classifies day off and stand-by cells', () {
      final dayOffs = roster.employees
          .expand((employee) => employee.shifts.values)
          .where((shift) => shift.kind == ShiftKind.dayOff);
      final standby = roster.employees
          .expand((employee) => employee.shifts.values)
          .where((shift) => shift.kind == ShiftKind.standby);

      expect(dayOffs.length, 285);
      expect(standby.length, 31);
      expect(standby.map((shift) => shift.raw).toSet(), {'22:00-07:00'});

      // Evening shifts that cross midnight are not stand-by.
      final lateEvening = roster.employees
          .expand((employee) => employee.shifts.values)
          .where((shift) => shift.raw == '18:00-02:00');
      expect(lateEvening, isNotEmpty);
      expect(
        lateEvening.every((shift) => shift.kind == ShiftKind.work),
        isTrue,
      );
    });

    test('has no unreadable cells', () {
      final unknown = roster.employees
          .expand((employee) => employee.shifts.values)
          .where((shift) => shift.kind == ShiftKind.unknown)
          .toList();
      expect(unknown, isEmpty);
    });

    test('every employee has a complete month', () {
      for (final employee in roster.employees) {
        expect(employee.shifts.length, 31, reason: employee.name);
      }
    });

    test('supports searching by name, number and payroll number', () {
      final novSina = roster.employees.firstWhere(
        (employee) => employee.payrollNo == '11899',
      );
      expect(novSina.matches('nov'), isTrue);
      expect(novSina.matches('11899'), isTrue);
      expect(novSina.matches('8'), isTrue);
      expect(novSina.matches('kit'), isFalse);
      expect(novSina.shifts[20]!.kind, ShiftKind.standby);
      expect(novSina.shifts[20]!.durationLabel, '9h');
    });
  });
}
