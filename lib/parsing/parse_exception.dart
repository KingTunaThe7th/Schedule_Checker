/// Raised when a PDF cannot be interpreted as a monthly work-schedule roster.
class RosterParseException implements Exception {
  const RosterParseException(this.message, {this.details});

  /// User-facing, non-technical explanation.
  final String message;

  /// Optional technical context (page number, expected vs found...).
  final String? details;

  @override
  String toString() => details == null ? message : '$message ($details)';
}
