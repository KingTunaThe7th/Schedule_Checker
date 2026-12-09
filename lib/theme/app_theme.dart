import 'package:material_ui/material_ui.dart';

import '../models/shift_kind.dart';

/// The exact colours required by the roster specification, plus a neutral
/// fallback for values the form does not define (e.g. `TRN`).
class ShiftPalette {
  const ShiftPalette._();

  /// Normal work shift.
  static const Color work = Color(0xFFFFFFFF);

  /// Day off ("Day Off" in the roster).
  static const Color dayOff = Color(0xFFBBDEFB);

  /// Stand-by / night shift (starts at 22:00 or later, ends 07:00).
  static const Color standby = Color(0xFFE1BEE7);

  /// Training (`TRN`) and anything unrecognised - not specified by the brief.
  static const Color other = Color(0xFFECEFF1);

  static const Color border = Color(0xFFCBD5E1);
  static const Color foreground = Color(0xFF1C1B1F);
  static const Color mutedForeground = Color(0xFF4B5563);

  static Color background(ShiftKind kind) => switch (kind) {
    ShiftKind.work => work,
    ShiftKind.dayOff => dayOff,
    ShiftKind.standby => standby,
    ShiftKind.training => other,
    ShiftKind.unknown => other,
  };

  static IconData icon(ShiftKind kind) => switch (kind) {
    ShiftKind.work => Icons.work_outline,
    ShiftKind.dayOff => Icons.beach_access_outlined,
    ShiftKind.standby => Icons.nightlight_round,
    ShiftKind.training => Icons.school_outlined,
    ShiftKind.unknown => Icons.help_outline,
  };
}

ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF0B57D0));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF4F6FB),
    visualDensity: VisualDensity.adaptivePlatformDensity,
  );
}
