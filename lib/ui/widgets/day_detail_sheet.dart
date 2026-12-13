import 'package:material_ui/material_ui.dart';

import '../../models/day_shift.dart';
import '../../models/employee.dart';
import '../../models/employee_comparison.dart';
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

/// Detail sheet for one day of the comparison, showing both employees' cells.
Future<void> showComparisonDayDetails(
  BuildContext context, {
  required Roster roster,
  required Employee left,
  required Employee right,
  required int day,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ComparisonDaySheet(
      roster: roster,
      left: left,
      right: right,
      day: day,
    ),
  );
}

class _ComparisonDaySheet extends StatelessWidget {
  const _ComparisonDaySheet({
    required this.roster,
    required this.left,
    required this.right,
    required this.day,
  });

  final Roster roster;
  final Employee left;
  final Employee right;
  final int day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = roster.dateFor(day);
    final status = EmployeeComparison.statusFor(
      left.shifts[day],
      right.shifts[day],
    );
    final matches =
        status == ComparisonStatus.sameShift ||
        status == ComparisonStatus.bothOff;

    final notice = switch (status) {
      ComparisonStatus.sameShift => 'Identical shift',
      ComparisonStatus.bothOff => 'Both employees are off',
      ComparisonStatus.differentShift => 'Different shifts',
      ComparisonStatus.leftWorksRightOff =>
        'Only ${left.displayName} has a shift',
      ComparisonStatus.rightWorksLeftOff =>
        'Only ${right.displayName} has a shift',
      ComparisonStatus.bothMissing => 'No shift for either employee',
    };

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$day',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${weekdayLong[date.weekday - 1]}, $day '
                        '${monthNames[roster.month - 1]} ${roster.year}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'A · B comparison',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: ShiftPalette.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _ComparisonPersonDetail(
              role: 'A',
              employee: left,
              shift: left.shifts[day],
            ),
            const SizedBox(height: 12),
            _ComparisonPersonDetail(
              role: 'B',
              employee: right,
              shift: right.shifts[day],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: matches ? const Color(0xFFE8F5E9) : ShiftPalette.other,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ShiftPalette.border),
              ),
              child: Row(
                children: [
                  Icon(
                    matches ? Icons.check_circle_outline : Icons.swap_horiz,
                    size: 18,
                    color: matches
                        ? const Color(0xFF2E7D32)
                        : ShiftPalette.foreground,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      notice,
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
      ),
    );
  }
}

class _ComparisonPersonDetail extends StatelessWidget {
  const _ComparisonPersonDetail({
    required this.role,
    required this.employee,
    required this.shift,
  });

  final String role;
  final Employee employee;
  final DayShift? shift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = shift;
    final tint = current == null
        ? theme.colorScheme.surfaceContainerHighest
        : ShiftPalette.background(current.kind);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ShiftPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: theme.colorScheme.surface,
                child: Text(
                  role,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  employee.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: ShiftPalette.foreground,
                  ),
                ),
              ),
              Text(
                '#${employee.payrollNo}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: ShiftPalette.foreground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _DetailRow(label: 'Shift code', value: current?.raw ?? 'No shift'),
          if (current != null && current.hasRange) ...[
            _DetailRow(label: 'Time', value: current.timeLabel),
            _DetailRow(label: 'Duration', value: current.durationLabel),
          ],
          if (current != null)
            _DetailRow(label: 'Category', value: current.kind.label),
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
