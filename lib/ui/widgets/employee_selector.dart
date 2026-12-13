import 'package:material_ui/material_ui.dart';

import '../../models/employee.dart';
import '../../theme/app_theme.dart';

/// Searchable employee picker.
///
/// Tapping the field opens a full-height search sheet with a live-filtered list:
/// typing a **name**, the **employee number** (`No.`) or the **payroll number**
/// narrows the roster immediately.
///
/// A `DropdownMenu` was tried first, but on Android its filter text field plus
/// the on-screen keyboard inside a scroll view caused an endless
/// viewport-metrics/layout loop; a dedicated sheet keeps the keyboard on its own
/// route and stays stable.
class EmployeeSelector extends StatelessWidget {
  const EmployeeSelector({
    super.key,
    required this.employees,
    required this.selectedPayrollNo,
    required this.onSelected,
    this.label = 'Find employee',
    this.excludedPayrollNo,
  });

  final List<Employee> employees;
  final String? selectedPayrollNo;
  final ValueChanged<String?> onSelected;

  /// Caption above the current selection ("Find employee" / "Compare with").
  final String label;

  /// Employee that cannot be picked here, so the two comparison sides can
  /// never be the same person.
  final String? excludedPayrollNo;

  Employee? get _selected {
    for (final employee in employees) {
      if (employee.payrollNo == selectedPayrollNo) return employee;
    }
    return employees.isEmpty ? null : employees.first;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: ListTile(
        onTap: employees.isEmpty ? null : () => _openSearch(context),
        leading: const Icon(Icons.search),
        title: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: ShiftPalette.mutedForeground,
          ),
        ),
        subtitle: Text(
          selected?.menuLabel ?? 'Select employee',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
        ),
        trailing: const Icon(Icons.arrow_drop_down),
      ),
    );
  }

  Future<void> _openSearch(BuildContext context) async {
    final payrollNo = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _EmployeeSearchSheet(
        employees: employees,
        selectedPayrollNo: selectedPayrollNo,
        excludedPayrollNo: excludedPayrollNo,
      ),
    );
    if (payrollNo != null) onSelected(payrollNo);
  }
}

class _EmployeeSearchSheet extends StatefulWidget {
  const _EmployeeSearchSheet({
    required this.employees,
    required this.selectedPayrollNo,
    this.excludedPayrollNo,
  });

  final List<Employee> employees;
  final String? selectedPayrollNo;
  final String? excludedPayrollNo;

  @override
  State<_EmployeeSearchSheet> createState() => _EmployeeSearchSheetState();
}

class _EmployeeSearchSheetState extends State<_EmployeeSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final available = widget.employees
        .where((employee) => employee.payrollNo != widget.excludedPayrollNo)
        .toList();
    final matches = available
        .where((employee) => employee.matches(_query))
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Name, employee no. or payroll no.',
                  prefixIcon: const Icon(Icons.search),
                  border: const OutlineInputBorder(),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Text(
                '${matches.length} of ${available.length} employees',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: ShiftPalette.mutedForeground,
                ),
              ),
            ),
            Expanded(
              child: matches.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'No employee matches "$_query".',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ShiftPalette.mutedForeground,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 12),
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final employee = matches[index];
                        final isSelected =
                            employee.payrollNo == widget.selectedPayrollNo;
                        return ListTile(
                          selected: isSelected,
                          leading: CircleAvatar(
                            radius: 18,
                            backgroundColor: isSelected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.primaryContainer,
                            child: Text(
                              employee.number,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? theme.colorScheme.onPrimary
                                    : theme.colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          title: Text(
                            employee.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Employee no. ${employee.number} · '
                            'Payroll ${employee.payrollNo}',
                          ),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check,
                                  color: theme.colorScheme.primary,
                                )
                              : null,
                          onTap: () =>
                              Navigator.of(context).pop(employee.payrollNo),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
