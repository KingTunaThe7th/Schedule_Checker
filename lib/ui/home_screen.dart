import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../models/employee.dart';
import '../models/employee_comparison.dart';
import '../models/roster.dart';
import '../state/roster_controller.dart';
import '../state/shuttle_alarm_controller.dart';
import '../theme/app_theme.dart';
import 'widgets/app_side_panel.dart';
import 'widgets/bus_times_view.dart';
import 'widgets/day_detail_sheet.dart';
import 'widgets/employee_comparison_view.dart';
import 'widgets/employee_selector.dart';
import 'widgets/month_grid.dart';
import 'widgets/month_list.dart';
import 'widgets/roster_summary_header.dart';
import 'widgets/shift_legend.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.alarmController,
  });

  final RosterController controller;
  final ShuttleAlarmController alarmController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  bool _gridView = true;
  AppSection _section = AppSection.shiftCalendar;
  late final Listenable _listenable;

  RosterController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listenable = Listenable.merge([_controller, widget.alarmController]);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.alarmController.reconcilePending());
    }
  }

  void _selectSection(AppSection section) {
    if (_section == section) return;
    setState(() => _section = section);
  }

  static const double _sidebarBreakpoint = 840;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _listenable,
      builder: (context, _) {
        final controller = _controller;
        final roster = controller.roster;
        final compare = controller.compareEmployee;
        final wide = MediaQuery.sizeOf(context).width >= _sidebarBreakpoint;
        final sidePanel = AppSidePanel(
          selected: _section,
          onSelected: _selectSection,
          activeAlarmCount: widget.alarmController.activeAlarmCount,
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(_section.label),
            actions: _section == AppSection.shiftCalendar
                ? [
                    if (roster != null && roster.employees.length > 1)
                      IconButton(
                        tooltip: compare == null
                            ? 'Compare two employees'
                            : 'Exit comparison',
                        onPressed: controller.toggleCompare,
                        icon: Icon(
                          compare == null ? Icons.compare_arrows : Icons.close,
                        ),
                      ),
                    IconButton(
                      tooltip: 'Import another roster PDF',
                      onPressed: controller.isImporting
                          ? null
                          : controller.pickAndImport,
                      icon: const Icon(Icons.upload_file_outlined),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'clear') _confirmClear();
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem<String>(
                          value: 'clear',
                          enabled: roster != null,
                          child: const Text('Remove saved roster'),
                        ),
                      ],
                    ),
                  ]
                : null,
          ),
          drawer: wide
              ? null
              : Drawer(
                  width: 288,
                  child: AppSidePanel(
                    selected: _section,
                    activeAlarmCount: widget.alarmController.activeAlarmCount,
                    onSelected: (section) {
                      Navigator.of(context).pop();
                      _selectSection(section);
                    },
                  ),
                ),
          body: Row(
            children: [
              if (wide) ...[
                SizedBox(width: 248, child: sidePanel),
                const VerticalDivider(width: 1),
              ],
              Expanded(
                child: _section == AppSection.shiftCalendar
                    ? Column(
                        children: [
                          if (controller.isImporting)
                            const LinearProgressIndicator(minHeight: 3),
                          Expanded(
                            child: _buildCalendarBody(context, controller),
                          ),
                        ],
                      )
                    : BusTimesView(controller: widget.alarmController),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCalendarBody(BuildContext context, RosterController controller) {
    if (controller.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final roster = controller.roster;
    final employee = controller.selectedEmployee;
    final compare = controller.compareEmployee;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        if (controller.errorMessage != null) ...[
          _ErrorBanner(
            message: controller.errorMessage!,
            details: controller.errorDetails,
            onRetry: controller.canRetry ? controller.retryLastImport : null,
            onDismiss: controller.dismissError,
          ),
          const SizedBox(height: 12),
        ],
        if (roster == null || employee == null)
          _EmptyState(
            busy: controller.isImporting,
            onImport: controller.pickAndImport,
            onLoadSample: kDebugMode ? () => _loadSample() : null,
          )
        else ...[
          RosterSummaryCard(roster: roster),
          const SizedBox(height: 12),
          EmployeeSelector(
            key: ValueKey(
              'select-${roster.fileName}-${roster.importedAt}-'
              '${employee.payrollNo}-${compare?.payrollNo}',
            ),
            employees: roster.sortedEmployees,
            selectedPayrollNo: employee.payrollNo,
            excludedPayrollNo: compare?.payrollNo,
            onSelected: controller.selectEmployee,
          ),
          const SizedBox(height: 12),
          if (compare == null)
            _buildSingleEmployeeSection(context, roster, employee, controller)
          else
            _buildComparisonSection(
              context,
              roster,
              employee,
              compare,
              controller,
            ),
        ],
      ],
    );
  }

  Widget _buildSingleEmployeeSection(
    BuildContext context,
    Roster roster,
    Employee employee,
    RosterController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.canCompare)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: controller.toggleCompare,
              icon: const Icon(Icons.compare_arrows, size: 18),
              label: const Text('Compare with another employee'),
            ),
          ),
        const SizedBox(height: 4),
        EmployeeSummaryCard(employee: employee, roster: roster),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                'Daily shifts',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.grid_view_outlined),
                  tooltip: 'Calendar grid',
                ),
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.view_list_outlined),
                  tooltip: 'List',
                ),
              ],
              selected: {_gridView},
              onSelectionChanged: (selection) =>
                  setState(() => _gridView = selection.first),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const ShiftLegend(),
        const SizedBox(height: 12),
        if (_gridView)
          MonthGrid(
            roster: roster,
            employee: employee,
            onDaySelected: (shift) => showDayDetails(
              context,
              roster: roster,
              employee: employee,
              shift: shift,
            ),
          )
        else
          MonthList(
            roster: roster,
            employee: employee,
            onDaySelected: (shift) => showDayDetails(
              context,
              roster: roster,
              employee: employee,
              shift: shift,
            ),
          ),
      ],
    );
  }

  Widget _buildComparisonSection(
    BuildContext context,
    Roster roster,
    Employee employee,
    Employee compare,
    RosterController controller,
  ) {
    final comparison = EmployeeComparison.build(
      roster: roster,
      left: employee,
      right: compare,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EmployeeSelector(
          key: ValueKey(
            'compare-${roster.fileName}-${roster.importedAt}-'
            '${employee.payrollNo}-${compare.payrollNo}',
          ),
          label: 'Compare with',
          employees: roster.sortedEmployees,
          selectedPayrollNo: compare.payrollNo,
          excludedPayrollNo: employee.payrollNo,
          onSelected: controller.selectCompareEmployee,
        ),
        const SizedBox(height: 12),
        EmployeeComparisonSummaryCard(
          comparison: comparison,
          onSwap: controller.swapComparison,
        ),
        const SizedBox(height: 16),
        Text(
          'Side-by-side',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        const ShiftLegend(),
        const SizedBox(height: 12),
        EmployeeComparisonView(
          comparison: comparison,
          onDaySelected: (entry) => showComparisonDayDetails(
            context,
            roster: roster,
            left: employee,
            right: compare,
            day: entry.day,
          ),
        ),
      ],
    );
  }

  /// Debug-only helper: parses a bundled sample roster through the *real*
  /// pdfrx pipeline, so the whole path can be exercised without picking a file.
  Future<void> _loadSample() async {
    try {
      final data = await rootBundle.load('assets/sample_roster.pdf');
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/sample_roster.pdf');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await _controller.importFromPath(
        file.path,
        displayName: 'sample_roster.pdf',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not load the sample roster: $error')),
      );
    }
  }

  Future<void> _confirmClear() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove saved roster?'),
        content: const Text(
          'The schedule stored on this device will be deleted. '
          'You can import the PDF again at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _controller.clearRoster();
    messenger.showSnackBar(
      const SnackBar(content: Text('Saved roster removed')),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({
    required this.message,
    required this.onDismiss,
    this.details,
    this.onRetry,
  });

  final String message;
  final String? details;
  final Future<void> Function()? onRetry;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = theme.colorScheme.onErrorContainer;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.error.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, size: 20, color: foreground),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: onDismiss,
                icon: Icon(Icons.close, size: 18, color: foreground),
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (details != null && details!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 30, right: 8),
              child: Text(
                details!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: foreground.withValues(alpha: 0.85),
                ),
              ),
            ),
          if (onRetry != null)
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 10),
              child: FilledButton.tonalIcon(
                onPressed: () => onRetry!(),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Try again'),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.busy,
    required this.onImport,
    this.onLoadSample,
  });

  final bool busy;
  final VoidCallback onImport;
  final VoidCallback? onLoadSample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        const SizedBox(height: 28),
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.event_note_outlined,
            size: 44,
            color: theme.colorScheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'No roster yet',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Import the monthly work-schedule PDF to see an employee shift '
          'calendar. The file is parsed on this device and never uploaded.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: ShiftPalette.mutedForeground,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: busy ? null : onImport,
          icon: const Icon(Icons.upload_file),
          label: const Text('Import roster PDF'),
        ),
        if (onLoadSample != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: busy ? null : onLoadSample,
            icon: const Icon(Icons.science_outlined, size: 18),
            label: const Text('Load sample roster (debug)'),
          ),
        ],
      ],
    );
  }
}
