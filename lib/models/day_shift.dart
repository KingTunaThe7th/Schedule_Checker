import 'shift_kind.dart';

/// One roster cell: what a single employee does on a single day of the month.
class DayShift {
  const DayShift({
    required this.day,
    required this.raw,
    required this.kind,
    this.startMinutes,
    this.endMinutes,
  });

  /// Day of month (1..31).
  final int day;

  /// The raw cell text exactly as normalised from the PDF, e.g. `22:00-07:00`,
  /// `Day Off`, `TRN`.
  final String raw;

  final ShiftKind kind;

  /// Minutes from midnight, only set for `HH:MM-HH:MM` cells.
  final int? startMinutes;
  final int? endMinutes;

  static final RegExp _timeRange = RegExp(
    r'^(\d{1,2}):(\d{2})\s*-\s*(\d{1,2}):(\d{2})$',
  );

  /// Normalises a raw PDF cell into a comparable value.
  ///
  /// The roster wraps narrow cells over two lines (`16:00-` / `00:00`) and
  /// splits `Day Off` into two words, so cell fragments are joined with a space
  /// upstream. This collapses that back into `16:00-00:00`.
  static String normalizeRaw(String input) {
    var value = input.replaceAll('\u00a0', ' ');
    value = value.replaceAll(RegExp(r'\s+'), ' ').trim();
    value = value.replaceAllMapped(
      RegExp(r'(\d{1,2}:\d{2})\s*-\s*(\d{1,2}:\d{2})'),
      (m) => '${m[1]}-${m[2]}',
    );
    return value;
  }

  factory DayShift.parse(int day, String rawText) {
    final raw = normalizeRaw(rawText);
    final match = _timeRange.firstMatch(raw);
    if (match != null) {
      final start = int.parse(match[1]!) * 60 + int.parse(match[2]!);
      final end = int.parse(match[3]!) * 60 + int.parse(match[4]!);
      return DayShift(
        day: day,
        raw: raw,
        kind: classifyRange(start, end),
        startMinutes: start,
        endMinutes: end,
      );
    }
    return DayShift(day: day, raw: raw, kind: classifyText(raw));
  }

  /// Pure classification of a minute range.
  ///
  /// A stand-by shift is one that starts at **22:00 or later** and runs
  /// **through 07:00**, i.e. `22:00-07:00`, `23:00-07:00`, `22:30-06:30`.
  /// Evening shifts that merely cross midnight (`15:30-00:00`, `18:00-02:00`)
  /// are normal work shifts.
  static ShiftKind classifyRange(int start, int end) {
    const tenPm = 22 * 60;
    const sevenAm = 7 * 60;
    if (start >= tenPm && end <= sevenAm && end < start) {
      return ShiftKind.standby;
    }
    return ShiftKind.work;
  }

  static ShiftKind classifyText(String raw) {
    final upper = raw.toUpperCase();
    if (upper.isEmpty) return ShiftKind.unknown;
    if (upper.startsWith('DAY OFF') || upper == 'OFF' || upper == 'DO') {
      return ShiftKind.dayOff;
    }
    if (upper.startsWith('TRN')) return ShiftKind.training;
    if (upper.contains('OFF')) return ShiftKind.dayOff;
    return ShiftKind.unknown;
  }

  bool get hasRange => startMinutes != null && endMinutes != null;

  /// Scheduled length in minutes, correctly wrapping past midnight.
  int? get durationMinutes {
    final start = startMinutes;
    final end = endMinutes;
    if (start == null || end == null) return null;
    final minutes = (end - start) % (24 * 60);
    return minutes == 0 ? 24 * 60 : minutes;
  }

  bool get crossesMidnight {
    final start = startMinutes;
    final end = endMinutes;
    return start != null && end != null && end < start;
  }

  /// Human readable length, e.g. `9h`, `8h 30m`.
  String get durationLabel {
    final minutes = durationMinutes;
    if (minutes == null) return '';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours == 0) return '${rest}m';
    if (rest == 0) return '${hours}h';
    return '${hours}h ${rest}m';
  }

  /// `22:00 → 07:00 (+1d)` for ranged cells, otherwise the raw text.
  String get timeLabel {
    if (!hasRange) return raw;
    final suffix = crossesMidnight ? ' (+1d)' : '';
    return '${_hhmm(startMinutes!)} → ${_hhmm(endMinutes!)}$suffix';
  }

  /// Compact label used inside calendar cells.
  String get shortLabel => switch (kind) {
    ShiftKind.dayOff => 'OFF',
    ShiftKind.training => 'TRN',
    ShiftKind.standby => startTimeLabel,
    ShiftKind.work => raw,
    ShiftKind.unknown => raw.isEmpty ? '–' : raw,
  };

  String get endTimeLabel => hasRange ? _hhmm(endMinutes!) : '';

  static String _hhmm(int minutes) {
    final h = (minutes ~/ 60) % 24;
    final m = minutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  String get startTimeLabel => hasRange ? _hhmm(startMinutes!) : '';

  Map<String, dynamic> toJson() => {
    'day': day,
    'raw': raw,
    'kind': kind.name,
    if (startMinutes != null) 'start': startMinutes,
    if (endMinutes != null) 'end': endMinutes,
  };

  factory DayShift.fromJson(Map<String, dynamic> json) {
    final raw = json['raw'] as String? ?? '';
    final parsed = DayShift.parse(json['day'] as int? ?? 0, raw);
    return DayShift(
      day: parsed.day,
      raw: parsed.raw,
      kind: ShiftKind.values.firstWhere(
        (kind) => kind.name == json['kind'],
        orElse: () => parsed.kind,
      ),
      startMinutes: json['start'] as int? ?? parsed.startMinutes,
      endMinutes: json['end'] as int? ?? parsed.endMinutes,
    );
  }
}
