import 'package:material_ui/material_ui.dart';

import '../../models/day_shift.dart';
import '../../models/employee_comparison.dart';
import '../../models/roster.dart';
import '../../theme/app_theme.dart';

/// Which days the comparison list shows.
enum ComparisonFilter { all, matches, differences }

/// Day-by-day side-by-side comparison of two employees.
///
/// Each row shows the day, employee A's cell, a match/difference marker and
/// employee B's cell, using the same palette as the single-employee calendar.
/// Both sides are always tinted *and* labelled, so the view never relies on
/// colour alone.
class EmployeeComparisonView extends StatefulWidget {
  const EmployeeComparisonView({
    super.key,
    required this.comparison,
    required this.onDaySelected,
  });

  final EmployeeComparison comparison;
  final ValueChanged<ComparisonDay> onDaySelected;

  @override
  State<EmployeeComparisonView> createState() => _EmployeeComparisonViewState();
}

class _EmployeeComparisonViewState extends State<EmployeeComparisonView> {
  ComparisonFilter _filter = ComparisonFilter.all;

  List<ComparisonDay> get _visible => switch (_filter) {
    ComparisonFilter.all => widget.comparison.days,
    ComparisonFilter.matches => widget.comparison.matchingDays,
    ComparisonFilter.differences => widget.comparison.differingDays,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comparison = widget.comparison;
    final visible = _visible;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _filterChip(ComparisonFilter.all, 'All ${comparison.days.length}'),
            _filterChip(
              ComparisonFilter.matches,
              'Matches ${comparison.matchesCount}',
            ),
            _filterChip(
              ComparisonFilter.differences,
              'Differences ${comparison.differenceCount}',
            ),
          ],
        ),
        const SizedBox(height: 10),
        _ColumnHeader(
          leftName: comparison.left.displayName,
          rightName: comparison.right.displayName,
        ),
        const SizedBox(height: 6),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              _filter == ComparisonFilter.matches
                  ? 'No identical days in this month.'
                  : 'No differing days in this month.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: ShiftPalette.mutedForeground,
              ),
            ),
          )
        else ...[
          for (final entry in visible) _buildRow(context, entry),
        ],
      ],
    );
  }

  Widget _filterChip(ComparisonFilter value, String label) {
    return ChoiceChip(
      key: ValueKey('compare-filter-${value.name}'),
      label: Text(label),
      selected: _filter == value,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _buildRow(BuildContext context, ComparisonDay entry) {
    final theme = Theme.of(context);
    final roster = widget.comparison.roster;
    final date = roster.dateFor(entry.day);
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;
    final matches = entry.matches;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        label: _semanticsLabel(entry, date),
        child: Material(
          key: ValueKey('comparison-row-${entry.day}'),
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => widget.onDaySelected(entry),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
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
                    width: 34,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entry.day}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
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
                  const SizedBox(width: 4),
                  Expanded(child: _ShiftCell(shift: entry.left)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: entry.status == ComparisonStatus.bothMissing
                        ? Text(
                            '–',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: ShiftPalette.mutedForeground,
                              fontWeight: FontWeight.w600,
                            ),
                          )
                        : Icon(
                            matches
                                ? Icons.check_circle_outline
                                : Icons.swap_horiz,
                            size: 17,
                            color: matches
                                ? const Color(0xFF2E7D32)
                                : ShiftPalette.mutedForeground,
                          ),
                  ),
                  Expanded(child: _ShiftCell(shift: entry.right)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _semanticsLabel(ComparisonDay entry, DateTime date) {
    final left = _spokenShift(entry.left);
    final right = _spokenShift(entry.right);
    final relation = switch (entry.status) {
      ComparisonStatus.sameShift => 'identical shift',
      ComparisonStatus.bothOff => 'both off',
      ComparisonStatus.differentShift => 'different shifts',
      ComparisonStatus.leftWorksRightOff => 'only A scheduled',
      ComparisonStatus.rightWorksLeftOff => 'only B scheduled',
      ComparisonStatus.bothMissing => 'no shift for either',
    };
    return 'Day ${entry.day}, ${weekdayLong[date.weekday - 1]}, '
        'A: $left, B: $right, $relation';
  }
}

String _spokenShift(DayShift? shift) {
  if (shift == null) return 'no shift';
  return shift.hasRange ? shift.timeLabel : shift.raw;
}

class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({required this.leftName, required this.rightName});

  final String leftName;
  final String rightName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelSmall?.copyWith(
      color: ShiftPalette.mutedForeground,
      fontWeight: FontWeight.w700,
    );
    return Row(
      children: [
        const SizedBox(width: 38),
        Expanded(
          child: Text(
            'A · $leftName',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        const SizedBox(width: 25),
        Expanded(
          child: Text(
            'B · $rightName',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

class _ShiftCell extends StatelessWidget {
  const _ShiftCell({required this.shift});

  final DayShift? shift;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = shift;

    return Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: current == null
            ? theme.colorScheme.surfaceContainerHighest
            : ShiftPalette.background(current.kind),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: current == null
              ? theme.colorScheme.outlineVariant
              : ShiftPalette.border,
        ),
      ),
      child: current == null
          ? Center(
              child: Text(
                '–',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: ShiftPalette.mutedForeground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : current.hasRange
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(current.startTimeLabel, style: _cellStyle(theme)),
                Text(current.endTimeLabel, style: _cellStyle(theme)),
              ],
            )
          : Center(
              child: Text(
                current.shortLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _cellStyle(theme),
              ),
            ),
    );
  }

  TextStyle? _cellStyle(ThemeData theme) =>
      theme.textTheme.labelSmall?.copyWith(
        fontSize: 10,
        height: 1.15,
        color: ShiftPalette.foreground,
        fontWeight: FontWeight.w600,
      );
}
