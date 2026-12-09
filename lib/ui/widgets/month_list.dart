import 'package:material_ui/material_ui.dart';

import '../../models/day_shift.dart';
import '../../models/employee.dart';
import '../../models/roster.dart';
import '../../theme/app_theme.dart';

/// Dense list alternative to [MonthGrid]; same colours, more detail per row.
class MonthList extends StatelessWidget {
  const MonthList({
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
    final theme = Theme.of(context);
    final now = DateTime.now();

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: daysInMonth,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final day = index + 1;
        final date = roster.dateFor(day);
        final shift = employee.shifts[day];
        final kind = shift?.kind;
        final isToday =
            date.year == now.year &&
            date.month == now.month &&
            date.day == now.day;

        return Material(
          color: shift == null
              ? theme.colorScheme.surfaceContainerHighest
              : ShiftPalette.background(shift.kind),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: shift == null ? null : () => onDaySelected(shift),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isToday
                      ? theme.colorScheme.primary
                      : ShiftPalette.border,
                  width: isToday ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$day',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: ShiftPalette.foreground,
                          ),
                        ),
                        Text(
                          weekdayShort[date.weekday - 1],
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: ShiftPalette.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shift == null ? 'No shift' : shift.timeLabel,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: ShiftPalette.foreground,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (kind != null) kind.label,
                            if (shift != null && shift.hasRange)
                              shift.durationLabel,
                          ].join(' · '),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: ShiftPalette.mutedForeground,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (kind != null)
                    Icon(
                      ShiftPalette.icon(kind),
                      size: 20,
                      color: ShiftPalette.foreground,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
