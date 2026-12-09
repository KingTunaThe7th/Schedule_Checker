import 'employee.dart';

/// Full month roster for one PDF.
class Roster {
  const Roster({
    required this.month,
    required this.year,
    required this.fileName,
    required this.importedAt,
    required this.employees,
  });

  /// 1..12
  final int month;
  final int year;

  /// Original PDF file name, shown in the app header.
  final String fileName;
  final DateTime importedAt;
  final List<Employee> employees;

  int get daysInMonth => DateTime(year, month + 1, 0).day;

  DateTime dateFor(int day) => DateTime(year, month, day);

  String get monthLabel => '${monthNames[month - 1]} $year';

  bool get isEmpty => employees.isEmpty;

  int get employeeCount => employees.length;

  Employee? byPayrollNo(String? payrollNo) {
    if (payrollNo == null) return null;
    for (final employee in employees) {
      if (employee.payrollNo == payrollNo) return employee;
    }
    return null;
  }

  Employee? byNumber(String? number) {
    if (number == null) return null;
    for (final employee in employees) {
      if (employee.number == number) return employee;
    }
    return null;
  }

  List<Employee> get sortedEmployees {
    final list = [...employees]
      ..sort((a, b) {
        final left = int.tryParse(a.number);
        final right = int.tryParse(b.number);
        if (left != null && right != null) return left.compareTo(right);
        return a.name.compareTo(b.name);
      });
    return list;
  }

  Map<String, dynamic> toJson() => {
    'month': month,
    'year': year,
    'fileName': fileName,
    'importedAt': importedAt.toIso8601String(),
    'employees': employees.map((e) => e.toJson()).toList(),
  };

  factory Roster.fromJson(Map<String, dynamic> json) => Roster(
    month: json['month'] as int,
    year: json['year'] as int,
    fileName: json['fileName'] as String? ?? '',
    importedAt:
        DateTime.tryParse(json['importedAt'] as String? ?? '') ??
        DateTime.now(),
    employees: (json['employees'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((e) => Employee.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

const List<String> monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Monday-first short weekday labels, matching the app's week layout.
const List<String> weekdayShort = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> weekdayLong = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
