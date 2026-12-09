/// A single positioned piece of text extracted from a PDF page.
///
/// This deliberately has **no** dependency on `pdfrx` (or Flutter) so the whole
/// roster parser can be unit-tested with pure Dart against real PDF geometry.
///
/// Coordinates are PDF points with the origin at the **top-left** of the page,
/// which is what PDF text extraction APIs (and `pdfrx`) report.
class TextChunk {
  const TextChunk({
    required this.text,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
  double get height => bottom - top;
  double get width => right - left;

  /// Distance between the horizontal centres of two chunks.
  double horizontalDistanceTo(TextChunk other) =>
      (centerX - other.centerX).abs();

  @override
  String toString() => 'TextChunk("$text", x=$left, y=$top)';
}

/// All positioned text of a single PDF page.
class PageTextChunks {
  const PageTextChunks({
    required this.pageNumber,
    required this.width,
    required this.height,
    required this.chunks,
  });

  final int pageNumber;
  final double width;
  final double height;
  final List<TextChunk> chunks;

  /// Rebuilds readable page text (line per visual row) from chunk geometry.
  ///
  /// Used for the "FOR: DECEMBER 2026" style header lookups so the parser never
  /// needs a second, differently-behaving text API.
  String toPlainText() {
    final sorted = [...chunks]
      ..sort((a, b) {
        final byRow = a.centerY.compareTo(b.centerY);
        return byRow != 0 ? byRow : a.left.compareTo(b.left);
      });

    final buffer = StringBuffer();
    double? rowY;
    for (final chunk in sorted) {
      if (rowY == null || (chunk.centerY - rowY).abs() > 1.5) {
        if (rowY != null) buffer.write('\n');
        rowY = chunk.centerY;
      } else {
        buffer.write(' ');
      }
      buffer.write(chunk.text);
    }
    return buffer.toString();
  }
}
