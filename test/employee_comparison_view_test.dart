import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schedule_checker/models/day_shift.dart';
import 'package:schedule_checker/models/employee.dart';
import 'package:schedule_checker/models/employee_comparison.dart';
import 'package:schedule_checker/models/roster.dart';
import 'package:schedule_checker/theme/app_theme.dart';
import 'package:schedule_checker/ui/widgets/employee_comparison_view.dart';

Roster buildRoster() => Roster(
  month: 12,
  year: 2026,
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
        // Day 6 missing on purpose.
      },
    ),
  ],
);

EmployeeComparison buildComparison() {
  final roster = buildRoster();
  return EmployeeComparison.build(
    roster: roster,
    left: roster.employees[0],
    right: roster.employees[1],
  );
}

Future<void> pumpView(
  WidgetTester tester, {
  ValueChanged<ComparisonDay>? onDaySelected,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: EmployeeComparisonView(
            comparison: buildComparison(),
            onDaySelected: onDaySelected ?? (_) {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('renders one row per day with match and difference markers', (
    tester,
  ) async {
    await pumpView(tester);

    expect(find.byKey(const ValueKey('comparison-row-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('comparison-row-31')), findsOneWidget);

    // Identical days: 1 (work), 2 (both off) and 3 (stand-by).
    expect(find.byIcon(Icons.check_circle_outline), findsNWidgets(3));
    // Every other day is marked as different (missing days are not matches).
    expect(find.byIcon(Icons.swap_horiz), findsWidgets);
  });

  testWidgets('filters to matches and differences', (tester) async {
    await pumpView(tester);

    await tester.tap(
      find.byKey(const ValueKey('compare-filter-differences')),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('comparison-row-1')), findsNothing);
    expect(find.byKey(const ValueKey('comparison-row-4')), findsOneWidget);
    expect(find.byKey(const ValueKey('comparison-row-5')), findsOneWidget);
    expect(find.byKey(const ValueKey('comparison-row-6')), findsOneWidget);
    // Missing-for-both days are not differences.
    expect(find.byKey(const ValueKey('comparison-row-7')), findsNothing);
    expect(find.byIcon(Icons.check_circle_outline), findsNothing);

    await tester.tap(find.byKey(const ValueKey('compare-filter-matches')));
    await tester.pump();

    expect(find.byKey(const ValueKey('comparison-row-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('comparison-row-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('comparison-row-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('comparison-row-4')), findsNothing);
  });

  testWidgets('tapping a row reports the comparison day', (tester) async {
    ComparisonDay? tapped;
    await pumpView(tester, onDaySelected: (entry) => tapped = entry);

    await tester.tap(find.byKey(const ValueKey('comparison-row-1')));
    await tester.pump();

    expect(tapped, isNotNull);
    expect(tapped!.day, 1);
    expect(tapped!.status, ComparisonStatus.sameShift);
  });

  testWidgets('uses the existing shift palette for both sides', (tester) async {
    await pumpView(tester);

    bool hasColor(Widget widget, Color color) =>
        widget is Container &&
        widget.decoration is BoxDecoration &&
        (widget.decoration! as BoxDecoration).color == color;

    // Day 2 is a day off for both employees; day 5 is off for A only.
    expect(
      find.byWidgetPredicate((w) => hasColor(w, ShiftPalette.dayOff)),
      findsNWidgets(3),
    );
    // Day 3 is a stand-by shift for both employees.
    expect(
      find.byWidgetPredicate((w) => hasColor(w, ShiftPalette.standby)),
      findsNWidgets(2),
    );
  });
}
