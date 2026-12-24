import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schedule_checker/models/day_shift.dart';
import 'package:schedule_checker/models/employee.dart';
import 'package:schedule_checker/models/roster.dart';
import 'package:schedule_checker/theme/app_theme.dart';
import 'package:schedule_checker/ui/widgets/month_grid.dart';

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
        1: DayShift.parse(1, '07:30-16:00'), // normal work -> white
        2: DayShift.parse(2, 'Day Off'), // day off     -> blue
        3: DayShift.parse(3, '22:00-07:00'), // stand-by    -> purple
        4: DayShift.parse(4, 'TRN'), // training    -> grey
      },
    ),
  ],
);

bool hasDecorationColor(Widget widget, Color color) =>
    widget is Ink &&
    widget.decoration is BoxDecoration &&
    (widget.decoration! as BoxDecoration).color == color;

void main() {
  testWidgets('colours cells by shift kind', (tester) async {
    final roster = buildRoster();
    DayShift? tapped;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: MonthGrid(
              roster: roster,
              employee: roster.employees.first,
              onDaySelected: (shift) => tapped = shift,
            ),
          ),
        ),
      ),
    );

    expect(
      find.byWidgetPredicate((w) => hasDecorationColor(w, ShiftPalette.work)),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => hasDecorationColor(w, ShiftPalette.dayOff)),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => hasDecorationColor(w, ShiftPalette.standby),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => hasDecorationColor(w, ShiftPalette.other)),
      findsOneWidget,
    );

    // The exact colours required by the specification.
    expect(ShiftPalette.work, const Color(0xFFFFFFFF));
    expect(ShiftPalette.dayOff, const Color(0xFFBBDEFB));
    expect(ShiftPalette.standby, const Color(0xFFE1BEE7));

    // Tapping a stand-by cell reports the full shift.
    await tester.tap(find.text('22:00'));
    await tester.pump();
    expect(tapped?.raw, '22:00-07:00');
    expect(tapped?.kind.name, 'standby');
  });

  testWidgets('aligns day 1 with its real weekday (Dec 2026 starts Tuesday)', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: MonthGrid(
              roster: buildRoster(),
              employee: buildRoster().employees.first,
              onDaySelected: (_) {},
            ),
          ),
        ),
      ),
    );

    // Tuesday is index 1 in the Monday-first header row.
    expect(find.text('1'), findsOneWidget);
    final dayCell = find.ancestor(
      of: find.text('1'),
      matching: find.byType(InkWell),
    );
    final tuesday = tester.getCenter(find.text('Tue'));
    final dayOne = tester.getCenter(dayCell);
    expect(
      (tuesday.dx - dayOne.dx).abs() < 12,
      isTrue,
      reason: 'Day 1 should sit under the Tuesday column',
    );
  });
}
