import 'package:material_ui/material_ui.dart';

import '../../models/day_shift.dart';
import '../../models/employee.dart';
import '../../models/roster.dart';
import '../../models/shift_kind.dart';
import '../../theme/app_theme.dart';

/// Detail sheet shown when a calendar cell is tapped.
Future<void> showDayDetails(
  BuildContext context, {
  required Roster roster,
  required Employee employee,
  required DayShift shift,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) =>
        _DayDetailsSheet(roster: roster, employee: employee, shift: shift),
  );
}

class _DayDetailsSheet extends StatelessWidget {
  const _DayDetailsSheet({
    required this.roster,
    required this.employee,
    required this.shift,
  });

  final Roster roster;
  final Employee employee;
  final DayShift shift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = roster.dateFor(shift.day);
    final kind = shift.kind;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: ShiftPalette.background(kind),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ShiftPalette.border),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${shift.day}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: ShiftPalette.foreground,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${weekdayLong[date.weekday - 1]}, ${shift.day} '
                      '${monthNames[roster.month - 1]} ${roster.year}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${employee.displayName} · #${employee.payrollNo}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: ShiftPalette.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _DetailRow(label: 'Shift code', value: shift.raw),
          if (shift.hasRange) _DetailRow(label: 'Time', value: shift.timeLabel),
          if (shift.hasRange)
            _DetailRow(label: 'Duration', value: shift.durationLabel),
          _DetailRow(label: 'Category', value: kind.label),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: ShiftPalette.background(kind),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ShiftPalette.border),
            ),
            child: Row(
              children: [
                Icon(
                  ShiftPalette.icon(kind),
                  size: 18,
                  color: ShiftPalette.foreground,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    kind == ShiftKind.dayOff
                        ? 'Day off - no shift scheduled'
                        : kind == ShiftKind.standby
                        ? 'Stand-by / night shift'
                        : kind == ShiftKind.training
                        ? 'Training day'
                        : 'Scheduled work shift',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: ShiftPalette.foreground,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: ShiftPalette.mutedForeground,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
