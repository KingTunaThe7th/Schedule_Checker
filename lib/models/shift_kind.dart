/// The kind of a roster cell, driving the colour of the calendar.
///
/// Colours (see `theme/shift_palette.dart`):
///  * [work]     -> white  `#FFFFFF` (normal work shift)
///  * [dayOff]   -> blue   `#BBDEFB` ("Day Off")
///  * [standby]  -> purple `#E1BEE7` (night / stand-by starting at 22:00 or later)
///  * [training] -> grey   `#ECEFF1` ("TRN" — not specified by the brief)
///  * [unknown]  -> grey   `#ECEFF1` (anything unparsable, never silently hidden)
enum ShiftKind {
  work,
  dayOff,
  standby,
  training,
  unknown;

  String get label => switch (this) {
    ShiftKind.work => 'Work shift',
    ShiftKind.dayOff => 'Day off',
    ShiftKind.standby => 'Stand-by',
    ShiftKind.training => 'Training',
    ShiftKind.unknown => 'Other',
  };

  bool get isRestDay => this == ShiftKind.dayOff;
}
