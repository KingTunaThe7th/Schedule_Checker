import 'dart:math' as math;

import 'package:pdfrx/pdfrx.dart';

import '../models/roster.dart';
import 'parse_exception.dart';
import 'roster_importer.dart';
import 'roster_parser.dart';
import 'text_chunk.dart';

/// On-device PDF text extraction with `pdfrx` (PDFium).
///
/// PDFium reports glyph rectangles in PDF page coordinates, where the origin is
/// the **bottom-left** corner and Y grows upwards, while [TextChunk] uses the
/// top-left origin used by every other text layout API. The conversion happens
/// in [_toChunk].
///
/// PDFium also hands back *characters*, not words, and its "fragments" can span
/// a whole line. Since a roster line contains up to 31 cells, fragments would
/// destroy column alignment - so characters are merged into words here using
/// the gap between glyphs.
class PdfRosterImporter implements RosterImporter {
  const PdfRosterImporter();

  @override
  Future<Roster> importRoster({
    required String filePath,
    required String fileName,
  }) async {
    PdfDocument? document;
    try {
      document = await PdfDocument.openFile(filePath);
      final pages = <PageTextChunks>[];
      for (final page in document.pages) {
        final text = await page.loadStructuredText(ensureLoaded: true);
        pages.add(
          PageTextChunks(
            pageNumber: page.pageNumber,
            width: page.width,
            height: page.height,
            chunks: _chunksFromPageText(text, page.height),
          ),
        );
      }
      return const RosterParser().parse(pages, fileName: fileName);
    } on RosterParseException {
      rethrow;
    } catch (error) {
      throw RosterParseException('Could not read this PDF.', details: '$error');
    } finally {
      await document?.dispose();
    }
  }

  List<TextChunk> _chunksFromPageText(PdfPageText text, double pageHeight) {
    final chunks = _mergeCharacters(text.fullText, text.charRects, pageHeight);
    if (chunks.isNotEmpty) return chunks;

    // Fallback: use PDFium's own fragments when no glyph geometry is available.
    return [
      for (final fragment in text.fragments)
        if (fragment.text.trim().isNotEmpty)
          _toChunk(
            text: fragment.text,
            bounds: fragment.bounds,
            pageHeight: pageHeight,
          ),
    ];
  }

  /// Merges a glyph stream into word-sized chunks.
  List<TextChunk> _mergeCharacters(
    String fullText,
    List<PdfRect> rects,
    double pageHeight,
  ) {
    final result = <TextChunk>[];
    final count = math.min(fullText.length, rects.length);
    if (count == 0) return result;

    var buffer = StringBuffer();
    double left = 0, top = 0, right = 0, bottom = 0;
    double? previousRight;
    double? previousCenterY;
    double? previousHeight;

    void flush() {
      final value = buffer.toString();
      if (value.trim().isNotEmpty) {
        result.add(
          _toChunk(
            text: value,
            bounds: PdfRect(left, top, right, bottom),
            pageHeight: pageHeight,
          ),
        );
      }
      buffer = StringBuffer();
      previousRight = null;
      previousCenterY = null;
      previousHeight = null;
    }

    for (var i = 0; i < count; i++) {
      final character = fullText[i];
      final rect = rects[i];

      if (character.trim().isEmpty) {
        // Spaces and line breaks always end a word.
        if (buffer.isNotEmpty) flush();
        continue;
      }
      if (rect.width <= 0 || rect.height <= 0) continue;

      final centerY = (rect.top + rect.bottom) / 2;
      final height = rect.height;
      if (buffer.isNotEmpty) {
        final lastRight = previousRight;
        final lastCenterY = previousCenterY;
        final lastHeight = previousHeight;
        final gap = rect.left - lastRight!;
        final sameLine =
            lastCenterY != null &&
            (centerY - lastCenterY).abs() <= height * 0.6;
        final maxGap = math.max(0.9, (lastHeight ?? height) * 0.22);
        if (!sameLine || gap > maxGap) flush();
      }

      if (buffer.isEmpty) {
        left = rect.left;
        top = rect.top;
        right = rect.right;
        bottom = rect.bottom;
      } else {
        left = math.min(left, rect.left);
        top = math.max(top, rect.top);
        right = math.max(right, rect.right);
        bottom = math.min(bottom, rect.bottom);
      }
      buffer.write(character);
      previousRight = rect.right;
      previousCenterY = centerY;
      previousHeight = height;
    }
    if (buffer.isNotEmpty) flush();
    return result;
  }

  TextChunk _toChunk({
    required String text,
    required PdfRect bounds,
    required double pageHeight,
  }) {
    // Flip the Y axis: PDF bottom-left origin -> top-left origin.
    return TextChunk(
      text: text,
      left: bounds.left,
      top: pageHeight - bounds.top,
      right: bounds.right,
      bottom: pageHeight - bounds.bottom,
    );
  }
}
