import 'package:material_ui/material_ui.dart';

import '../../models/day_shift.dart';
import '../../models/employee.dart';
import '../../models/roster.dart';
import '../../models/shift_kind.dart';
import '../../theme/app_theme.dart';

/// Month calendar: 7 columns, aligned to the real weekday of day 1
/// (December 2026 starts on a Tuesday).
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.roster,
    required this.employee,
    required this.onDaySelected,
  });

  final Roster roster;
  final Employee employee;
  final ValueChanged<DayShift> onDaySelected;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = roster.daysInMonth;
    // Monday-first: weekday 1 (Mon) -> 0 leading blanks.
    final leading = DateTime(roster.year, roster.month, 1).weekday - 1;
    final rowCount = ((leading + daysInMonth) / 7).ceil();
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final label in weekdayShort)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: textTheme.labelSmall?.copyWith(
                      color: ShiftPalette.mutedForeground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
            childAspectRatio: 0.66,
          ),
          itemCount: rowCount * 7,
          itemBuilder: (context, index) {
            final day = index - leading + 1;
            if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
            final date = roster.dateFor(day);
            final shift = employee.shifts[day];
            final isToday =
                date.year == now.year &&
                date.month == now.month &&
                date.day == now.day;
            return _DayCell(
              day: day,
              date: date,
              shift: shift,
              isToday: isToday,
              onTap: shift == null ? null : () => onDaySelected(shift),
            );
          },
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.date,
    required this.shift,
    required this.isToday,
    this.onTap,
  });

  final int day;
  final DateTime date;
  final DayShift? shift;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = shift;
    final kind = current?.kind ?? ShiftKind.unknown;
    final weekday = weekdayLong[date.weekday - 1];

    return Semantics(
      button: onTap != null,
      label: current == null
          ? 'Day $day, $weekday, no shift'
          : 'Day $day, $weekday, ${current.raw}, ${kind.label}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Ink(
          decoration: BoxDecoration(
            color: current == null
                ? Colors.transparent
                : ShiftPalette.background(kind),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isToday
                  ? theme.colorScheme.primary
                  : current == null
                  ? Colors.transparent
                  : ShiftPalette.border,
              width: isToday ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '$day',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: ShiftPalette.foreground,
                      ),
                    ),
                    const Spacer(),
                    if (kind == ShiftKind.standby)
                      const Icon(
                        Icons.nightlight_round,
                        size: 10,
                        color: ShiftPalette.foreground,
                      ),
                    if (kind == ShiftKind.dayOff)
                      const Icon(
                        Icons.beach_access_outlined,
                        size: 10,
                        color: ShiftPalette.foreground,
                      ),
                  ],
                ),
                const Spacer(),
                if (current != null && current.hasRange) ...[
                  Text(current.startTimeLabel, style: _cellStyle(theme)),
                  Text(current.endTimeLabel, style: _cellStyle(theme)),
                ] else if (current != null)
                  Text(
                    current.shortLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _cellStyle(theme),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TextStyle? _cellStyle(ThemeData theme) =>
      theme.textTheme.labelSmall?.copyWith(
        fontSize: 9.5,
        height: 1.15,
        color: ShiftPalette.foreground,
        fontWeight: FontWeight.w600,
      );
}
