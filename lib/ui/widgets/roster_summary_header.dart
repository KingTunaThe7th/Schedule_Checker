import 'package:material_ui/material_ui.dart';

import '../../models/employee.dart';
import '../../models/employee_comparison.dart';
import '../../models/roster.dart';
import '../../theme/app_theme.dart';

/// Header describing the imported PDF (month, file, import time).
class RosterSummaryCard extends StatelessWidget {
  const RosterSummaryCard({super.key, required this.roster});

  final Roster roster;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _SummaryShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_month_outlined,
                size: 22,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  roster.monthLabel,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text('${roster.employeeCount} staff'),
                labelStyle: theme.textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            roster.fileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: ShiftPalette.mutedForeground,
            ),
          ),
          Text(
            'Imported ${formatDateTime(roster.importedAt)}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: ShiftPalette.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

String formatDateTime(DateTime value) {
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '${value.day} ${monthNames[value.month - 1]} ${value.year}, $hour:$minute';
}

class _SummaryShell extends StatelessWidget {
  const _SummaryShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ShiftPalette.border),
      ),
      child: child,
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ShiftPalette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: ShiftPalette.foreground),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: ShiftPalette.foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Summary of the currently selected employee.
class EmployeeSummaryCard extends StatelessWidget {
  const EmployeeSummaryCard({
    super.key,
    required this.employee,
    required this.roster,
  });

  final Employee employee;
  final Roster roster;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hours = employee.totalScheduledHours;
    final formattedHours = hours % 1 == 0
        ? hours.toStringAsFixed(0)
        : hours.toStringAsFixed(1);

    return _SummaryShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  employee.displayName.isEmpty
                      ? '?'
                      : employee.displayName.substring(0, 1).toUpperCase(),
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
                      employee.displayName,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Employee no. ${employee.number} · Payroll ${employee.payrollNo}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: ShiftPalette.mutedForeground,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatChip(
                icon: Icons.work_outline,
                label: '${employee.workDays} work',
                color: ShiftPalette.work,
              ),
              _StatChip(
                icon: Icons.beach_access_outlined,
                label: '${employee.dayOffCount} off',
                color: ShiftPalette.dayOff,
              ),
              _StatChip(
                icon: Icons.nightlight_round,
                label: '${employee.standbyCount} stand-by',
                color: ShiftPalette.standby,
              ),
              _StatChip(
                icon: Icons.school_outlined,
                label: '${employee.trainingCount} training',
                color: ShiftPalette.other,
              ),
              _StatChip(
                icon: Icons.schedule,
                label: '$formattedHours h scheduled',
                color: theme.colorScheme.surfaceContainerHighest,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Summary of a two-employee comparison: both identities plus the counts that
/// make the side-by-side view easy to read at a glance.
class EmployeeComparisonSummaryCard extends StatelessWidget {
  const EmployeeComparisonSummaryCard({
    super.key,
    required this.comparison,
    this.onSwap,
  });

  final EmployeeComparison comparison;
  final VoidCallback? onSwap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leftHours = _hoursText(comparison.leftHours);
    final rightHours = _hoursText(comparison.rightHours);

    return _SummaryShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _ComparisonPerson(
                  employee: comparison.left,
                  role: 'A',
                  hours: leftHours,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: IconButton.filledTonal(
                  onPressed: onSwap,
                  tooltip: 'Swap A and B',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.swap_horiz, size: 18),
                ),
              ),
              Expanded(
                child: _ComparisonPerson(
                  employee: comparison.right,
                  role: 'B',
                  hours: rightHours,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatChip(
                icon: Icons.check_circle_outline,
                label: '${comparison.identicalCount} identical',
                color: ShiftPalette.work,
              ),
              _StatChip(
                icon: Icons.beach_access_outlined,
                label: '${comparison.bothOffCount} both off',
                color: ShiftPalette.dayOff,
              ),
              _StatChip(
                icon: Icons.swap_horiz,
                label: '${comparison.differenceCount} differ',
                color: ShiftPalette.other,
              ),
              _StatChip(
                icon: Icons.schedule,
                label: _deltaText(comparison.hoursDifference),
                color: theme.colorScheme.surfaceContainerHighest,
              ),
            ],
          ),
          if (comparison.leftOnlyCount > 0 || comparison.rightOnlyCount > 0) ...[
            const SizedBox(height: 8),
            Text(
              '${comparison.leftOnlyCount} day(s) only A has a shift · '
              '${comparison.rightOnlyCount} only B',
              style: theme.textTheme.labelSmall?.copyWith(
                color: ShiftPalette.mutedForeground,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ComparisonPerson extends StatelessWidget {
  const _ComparisonPerson({
    required this.employee,
    required this.role,
    required this.hours,
  });

  final Employee employee;
  final String role;
  final String hours;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = employee.displayName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: role == 'A'
              ? theme.colorScheme.primaryContainer
              : theme.colorScheme.secondaryContainer,
          child: Text(
            name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: role == 'A'
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSecondaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          '$role · #${employee.payrollNo} · $hours h',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: ShiftPalette.mutedForeground,
          ),
        ),
      ],
    );
  }
}

String _hoursText(double hours) =>
    hours % 1 == 0 ? hours.toStringAsFixed(0) : hours.toStringAsFixed(1);

String _deltaText(double delta) {
  final rounded = (delta * 10).round() / 10;
  if (rounded == 0) return 'Hours match';
  final sign = rounded > 0 ? '+' : '−';
  return '$sign${_hoursText(rounded.abs())} h for A';
}
