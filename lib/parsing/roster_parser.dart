import '../models/day_shift.dart';
import '../models/employee.dart';
import '../models/roster.dart';
import 'parse_exception.dart';
import 'text_chunk.dart';

/// Parses monthly Work-Schedule roster PDFs ("FOR: DECEMBER 2026" form,
/// Form Ref. FR HR 004-07) into a [Roster].
///
/// The parser is layout driven and works only from positioned text, so it runs
/// identically on device and in tests:
///
///  1. Find the *day header row* - the visual row containing an ascending run
///     of integers starting at 1 (the `1 2 3 ... 31` date strip).
///  2. Derive the day column geometry from that row: centre of day 1 plus the
///     constant column pitch. Column assignment uses word **centres**, because
///     times are left-aligned while `Day Off` is centre-aligned.
///  3. Find employee *row anchors* from the far-left `No.` column, then cut the
///     page into horizontal bands at the midpoints between anchors.
///  4. Inside each band: `No.` = leftmost number, `Payroll No.` = rightmost
///     number left of the grid, `NAME` = the remaining words.
///  5. Rebuild every day cell by sorting its fragments top-to-bottom /
///     left-to-right and joining them, which fixes the two-line wrap
///     (`16:00-` + `00:00` -> `16:00-00:00`).
///  6. Pages without a day header (e.g. the Acrobat Sign certificate page) are
///     skipped.
class RosterParser {
  const RosterParser();

  /// Chunks whose vertical centres are within this many points belong to the
  /// same visual line.
  static const double _rowTolerance = 1.2;

  Roster parse(List<PageTextChunks> pages, {String fileName = ''}) {
    if (pages.isEmpty) {
      throw const RosterParseException('The PDF has no readable pages.');
    }

    final byPayroll = <String, Employee>{};
    var tablePages = 0;

    for (final page in pages) {
      final employees = _parsePage(page);
      if (employees == null) continue;
      tablePages++;
      for (final employee in employees) {
        final key = employee.payrollNo.isNotEmpty
            ? employee.payrollNo
            : '${employee.number}|${employee.name}';
        final existing = byPayroll[key];
        if (existing == null ||
            employee.shifts.length > existing.shifts.length) {
          byPayroll[key] = employee;
        }
      }
    }

    if (byPayroll.isEmpty) {
      throw RosterParseException(
        'No employee rows found in this PDF.',
        details:
            'No page contained a day header (1..31) with staff rows. '
            'Is this a monthly Work-Schedule roster?',
      );
    }

    final period = _findPeriod(pages, fileName);
    if (period == null) {
      throw RosterParseException(
        'Could not read the roster month from this PDF.',
        details:
            'Expected a header line such as "FOR: DECEMBER 2026". '
            'Found $tablePages roster page(s) but no month.',
      );
    }

    final employees = byPayroll.values.toList();
    return Roster(
      month: period.month,
      year: period.year,
      fileName: fileName,
      importedAt: DateTime.now(),
      employees: employees,
    );
  }

  // ---------------------------------------------------------------------------
  // Period ("FOR: DECEMBER 2026")
  // ---------------------------------------------------------------------------

  ({int month, int year})? _findPeriod(
    List<PageTextChunks> pages,
    String fileName,
  ) {
    final text = pages.map((page) => page.toPlainText()).join('\n');
    final upper = text.toUpperCase();

    final patterns = <RegExp>[
      RegExp(r'FOR\s*[:\-]?\s*([A-Z]{3,10})\s+(\d{4})'),
      RegExp(r'EFFECTIVE.{0,40}?([A-Z]{3,10})\s+(\d{4})'),
      RegExp(r'ROSTER.{0,60}?([A-Z]{3,10})\s+(\d{4})'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(upper);
      final period = _periodFrom(match?.group(1), match?.group(2));
      if (period != null) return period;
    }

    if (fileName.isNotEmpty) {
      final match = RegExp(r'([A-Za-z]{3,10})[\s_\-]*(\d{4})')
          .firstMatch(fileName.toUpperCase());
      final period = _periodFrom(match?.group(1), match?.group(2));
      if (period != null) return period;
    }
    return null;
  }

  ({int month, int year})? _periodFrom(String? monthToken, String? yearToken) {
    if (monthToken == null || yearToken == null) return null;
    final month = _monthNumber(monthToken);
    final year = int.tryParse(yearToken);
    if (month == null || year == null || year < 1990 || year > 2100) {
      return null;
    }
    return (month: month, year: year);
  }

  int? _monthNumber(String token) {
    final key = token.toUpperCase();
    for (var i = 0; i < _monthKeys.length; i++) {
      if (_monthKeys[i].contains(key) && key.length >= 3) return i + 1;
    }
    return null;
  }

  static const List<List<String>> _monthKeys = [
    ['JANUARY', 'JAN'],
    ['FEBRUARY', 'FEB'],
    ['MARCH', 'MAR'],
    ['APRIL', 'APR'],
    ['MAY'],
    ['JUNE', 'JUN'],
    ['JULY', 'JUL'],
    ['AUGUST', 'AUG'],
    ['SEPTEMBER', 'SEP'],
    ['OCTOBER', 'OCT'],
    ['NOVEMBER', 'NOV'],
    ['DECEMBER', 'DEC'],
  ];

  // ---------------------------------------------------------------------------
  // Page / row geometry
  // ---------------------------------------------------------------------------

  List<Employee>? _parsePage(PageTextChunks page) {
    final rows = _groupRows(page.chunks);
    final header = _findDateRow(rows);
    if (header == null) return null;

    final dayNumbers = header.numbers
        .map((chunk) => int.parse(chunk.text.trim()))
        .toList();
    final pitch = header.pitch;
    final dayGridLeft = header.firstCenter - pitch / 2;
    final dayGridRight = header.firstCenter + (dayNumbers.length - 0.5) * pitch;

    final nameHeaderLeft = _headerLeft(rows, header.row.centerY, 'NAME');
    final serialLimit = nameHeaderLeft ?? dayGridLeft * 0.55;

    // Row anchors: the far-left "No." serial of every employee row.
    final anchorYs = <double>[];
    for (final row in rows) {
      if (row.centerY <= header.row.centerY + 2) continue;
      for (final chunk in row.sortedByX) {
        final value = _asInt(chunk.text);
        if (value == null || value < 1 || value > 999) continue;
        if (chunk.centerX >= serialLimit) continue;
        anchorYs.add(row.centerY);
        break;
      }
    }
    if (anchorYs.isEmpty) return null;

    final rowPitch = anchorYs.length > 1
        ? (anchorYs.last - anchorYs.first) / (anchorYs.length - 1)
        : 18.0;

    // Split the day grid into columns, then cluster each column vertically.
    // Clustering per column (rather than cutting horizontal bands) keeps a
    // cell's wrapped second line together with its first line even when the
    // row is tight.
    final columnChunks = <int, List<TextChunk>>{};
    for (final chunk in page.chunks) {
      if (chunk.centerY <= header.row.centerY) continue;
      if (chunk.centerX < dayGridLeft - pitch * 0.25) continue;
      if (chunk.centerX > dayGridRight) continue;
      final index = ((chunk.centerX - header.firstCenter) / pitch)
          .round()
          .clamp(0, dayNumbers.length - 1);
      columnChunks.putIfAbsent(dayNumbers[index], () => []).add(chunk);
    }

    // rowIndex -> day -> cell text
    final cellTexts = <int, Map<int, String>>{};
    columnChunks.forEach((day, chunks) {
      chunks.sort((a, b) {
        final dy = a.centerY - b.centerY;
        // Fragments on the same visual line (e.g. "Day" + "Off") must be read
        // left-to-right; only clearly different lines are sorted vertically.
        if (dy.abs() > 0.6) return dy.compareTo(0);
        return a.left.compareTo(b.left);
      });
      var cluster = <TextChunk>[];

      void flushCluster() {
        if (cluster.isEmpty) return;
        final topLine = cluster.first.centerY;
        var nearest = -1;
        var nearestDistance = double.infinity;
        for (var i = 0; i < anchorYs.length; i++) {
          final distance = (anchorYs[i] - topLine).abs();
          if (distance < nearestDistance) {
            nearestDistance = distance;
            nearest = i;
          }
        }
        if (nearest >= 0 && nearestDistance <= rowPitch * 0.6) {
          final text = cluster.map((chunk) => chunk.text).join(' ');
          cellTexts.putIfAbsent(nearest, () => {})[day] = text;
        }
        cluster = <TextChunk>[];
      }

      double? previousY;
      for (final chunk in chunks) {
        if (previousY != null && chunk.centerY - previousY > rowPitch * 0.55) {
          flushCluster();
        }
        cluster.add(chunk);
        previousY = chunk.centerY;
      }
      flushCluster();
    });

    final employees = <Employee>[];
    for (var i = 0; i < anchorYs.length; i++) {
      final bandTop = i == 0
          ? anchorYs[i] - rowPitch * 0.5
          : (anchorYs[i - 1] + anchorYs[i]) / 2;
      final bandBottom = i == anchorYs.length - 1
          ? anchorYs[i] + rowPitch * 0.5
          : (anchorYs[i] + anchorYs[i + 1]) / 2;
      final identityChunks = page.chunks
          .where(
            (chunk) =>
                chunk.centerY >= bandTop &&
                chunk.centerY < bandBottom &&
                chunk.centerX < dayGridLeft - pitch * 0.25,
          )
          .toList();

      final employee = _buildEmployee(
        identityChunks: identityChunks,
        cells: cellTexts[i] ?? const {},
        totalsZone: page.chunks
            .where(
              (chunk) =>
                  chunk.centerY >= bandTop &&
                  chunk.centerY < bandBottom &&
                  chunk.centerX > dayGridRight,
            )
            .toList(),
      );
      if (employee != null) employees.add(employee);
    }
    return employees;
  }

  Employee? _buildEmployee({
    required List<TextChunk> identityChunks,
    required Map<int, String> cells,
    required List<TextChunk> totalsZone,
  }) {
    // A real employee row has (almost) every day of the month filled in.
    if (cells.length < 20) return null;

    final numbers =
        identityChunks.where((chunk) => _asInt(chunk.text) != null).toList()
          ..sort((a, b) => a.centerX.compareTo(b.centerX));
    if (numbers.length < 2) return null;

    final serial = numbers.first;
    final payroll = numbers.last;
    if (payroll.centerX <= serial.centerX) return null;

    final nameChunks =
        identityChunks
            .where(
              (chunk) =>
                  !identical(chunk, serial) && !identical(chunk, payroll),
            )
            .toList()
          ..sort((a, b) => a.left.compareTo(b.left));
    final name = nameChunks
        .map((chunk) => chunk.text.trim())
        .where((text) => text.isNotEmpty)
        .join(' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (name.isEmpty) return null;

    final shifts = <int, DayShift>{};
    cells.forEach((day, text) {
      final raw = DayShift.normalizeRaw(text);
      if (raw.isEmpty) return;
      shifts[day] = DayShift.parse(day, raw);
    });
    if (shifts.isEmpty) return null;

    final totals =
        totalsZone
            .where((chunk) => double.tryParse(chunk.text.trim()) != null)
            .toList()
          ..sort((a, b) => a.centerX.compareTo(b.centerX));

    return Employee(
      number: serial.text.trim(),
      name: name,
      payrollNo: payroll.text.trim(),
      shifts: shifts,
      hoursCurrent: totals.isNotEmpty
          ? double.tryParse(totals.first.text.trim())
          : null,
      hoursYtd: totals.length > 1
          ? double.tryParse(totals[1].text.trim())
          : null,
    );
  }

  /// Groups chunks into visual rows using a small vertical tolerance.
  List<_VisualRow> _groupRows(List<TextChunk> chunks) {
    final sorted = [...chunks]..sort((a, b) => a.centerY.compareTo(b.centerY));
    final rows = <_VisualRow>[];
    for (final chunk in sorted) {
      if (rows.isNotEmpty &&
          (chunk.centerY - rows.last.centerY).abs() <= _rowTolerance) {
        rows.last.add(chunk);
      } else {
        rows.add(_VisualRow()..add(chunk));
      }
    }
    return rows;
  }

  ({_VisualRow row, List<TextChunk> numbers, double firstCenter, double pitch})?
  _findDateRow(List<_VisualRow> rows) {
    _VisualRow? bestRow;
    List<TextChunk>? bestRun;

    for (final row in rows) {
      final integers = row.sortedByX
          .where((chunk) => _asInt(chunk.text) != null)
          .toList();
      final run = <TextChunk>[];
      var expected = 1;
      for (final chunk in integers) {
        if (_asInt(chunk.text) == expected) {
          run.add(chunk);
          expected++;
        }
      }
      if (run.length >= 20 &&
          (bestRun == null || run.length > bestRun.length)) {
        bestRow = row;
        bestRun = run;
      }
    }

    if (bestRow == null || bestRun == null || bestRun.length < 20) return null;
    final first = bestRun.first.centerX;
    final pitch = (bestRun.last.centerX - first) / (bestRun.length - 1);
    if (pitch <= 0) return null;
    return (row: bestRow, numbers: bestRun, firstCenter: first, pitch: pitch);
  }

  double? _headerLeft(
    List<_VisualRow> rows,
    double dateRowCenterY,
    String label,
  ) {
    for (final row in rows) {
      if (row.centerY >= dateRowCenterY - 0.5) continue;
      for (final chunk in row.chunks) {
        if (chunk.text.trim().toUpperCase() == label) return chunk.left;
      }
    }
    return null;
  }

  static int? _asInt(String text) {
    final trimmed = text.trim();
    // Up to 6 digits: row serials (1..999) and 5-digit payroll numbers.
    if (!RegExp(r'^\d{1,6}$').hasMatch(trimmed)) return null;
    return int.tryParse(trimmed);
  }
}

/// A visual line of chunks, kept with a running vertical centre.
class _VisualRow {
  final List<TextChunk> chunks = [];
  double _sum = 0;

  void add(TextChunk chunk) {
    chunks.add(chunk);
    _sum += chunk.centerY;
  }

  double get centerY => _sum / chunks.length;

  List<TextChunk> get sortedByX =>
      [...chunks]..sort((a, b) => a.left.compareTo(b.left));
}
