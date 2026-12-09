import 'day_shift.dart';
import 'shift_kind.dart';

/// A single employee row of the roster.
class Employee {
  const Employee({
    required this.number,
    required this.name,
    required this.payrollNo,
    required this.shifts,
    this.hoursCurrent,
    this.hoursYtd,
  });

  /// The `No.` column (1..44 in the reference roster).
  ///
  /// The form has no separate "employee number" field, so this is what the app
  /// presents as the employee number.
  final String number;

  final String name;
  final String payrollNo;

  /// Day of month -> shift. Complete for a valid row (28..31 entries).
  final Map<int, DayShift> shifts;

  /// `Total Hour` columns printed at the right of the roster (optional).
  final double? hoursCurrent;
  final double? hoursYtd;

  String get displayName => name.trim().isEmpty ? payrollNo : name.trim();

  /// Case-insensitive haystack for the searchable dropdown: name, employee
  /// number and payroll number all match.
  String get searchHaystack =>
      '$name $number $payrollNo'.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return searchHaystack.contains(needle);
  }

  /// `12 · Muong Vannak · #11897`
  String get menuLabel => '$number · $displayName · #$payrollNo';

  List<DayShift> get sortedShifts {
    final list = shifts.values.toList()..sort((a, b) => a.day.compareTo(b.day));
    return list;
  }

  int countOf(ShiftKind kind) =>
      shifts.values.where((shift) => shift.kind == kind).length;

  double get totalScheduledHours {
    var minutes = 0;
    for (final shift in shifts.values) {
      minutes += shift.durationMinutes ?? 0;
    }
    return minutes / 60;
  }

  int get workDays => countOf(ShiftKind.work);
  int get dayOffCount => countOf(ShiftKind.dayOff);
  int get standbyCount => countOf(ShiftKind.standby);
  int get trainingCount => countOf(ShiftKind.training);

  Map<String, dynamic> toJson() => {
    'number': number,
    'name': name,
    'payrollNo': payrollNo,
    'shifts': {
      for (final entry in shifts.entries)
        entry.key.toString(): entry.value.toJson(),
    },
    if (hoursCurrent != null) 'hoursCurrent': hoursCurrent,
    if (hoursYtd != null) 'hoursYtd': hoursYtd,
  };

  factory Employee.fromJson(Map<String, dynamic> json) {
    final rawShifts = json['shifts'] as Map<String, dynamic>? ?? const {};
    final shifts = <int, DayShift>{};
    rawShifts.forEach((key, value) {
      final day = int.tryParse(key);
      if (day == null || value is! Map) return;
      shifts[day] = DayShift.fromJson(Map<String, dynamic>.from(value));
    });
    return Employee(
      number: json['number'] as String? ?? '',
      name: json['name'] as String? ?? '',
      payrollNo: json['payrollNo'] as String? ?? '',
      shifts: shifts,
      hoursCurrent: (json['hoursCurrent'] as num?)?.toDouble(),
      hoursYtd: (json['hoursYtd'] as num?)?.toDouble(),
    );
  }
}
