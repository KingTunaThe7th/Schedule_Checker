// Bridge between the browser and the *existing* Dart roster parser.
//
// Compiled with `dart compile js` and inlined into the single-file web build, so
// the web app and the Android app share exactly one implementation of the
// parsing + shift-classification rules (no JS re-implementation to drift).
//
// Exposed API (called from web_app/app.js):
//
//   window.parseRoster(pagesJson, fileName) -> JSON string
//     pagesJson: '[{"w":841.92,"h":595.32,"words":[[l,t,r,b,"text"],...]},...]'
//     returns:   '{"ok":true,"roster":{...}}'
//                '{"ok":false,"message":"...","details":"..."}'
import 'dart:convert';
import 'dart:js_interop';

import 'package:schedule_checker/parsing/parse_exception.dart';
import 'package:schedule_checker/parsing/roster_parser.dart';
import 'package:schedule_checker/parsing/text_chunk.dart';

/// Publishes the parser as `window.parseRoster` for web_app/app.js.
@JS('parseRoster')
external set _publishParser(JSFunction function);

void main() {
  _publishParser = _parseRoster.toJS;
}

JSString _parseRoster(JSString pagesJson, JSString fileName) {
  try {
    final pages = _decodePages(pagesJson.toDart);
    final roster = const RosterParser().parse(pages, fileName: fileName.toDart);
    return jsonEncode({'ok': true, 'roster': roster.toJson()}).toJS;
  } on RosterParseException catch (error) {
    return jsonEncode({
      'ok': false,
      'message': error.message,
      'details': error.details,
    }).toJS;
  } catch (error) {
    return jsonEncode({
      'ok': false,
      'message': 'Could not read this PDF.',
      'details': '$error',
    }).toJS;
  }
}

List<PageTextChunks> _decodePages(String json) {
  final raw = jsonDecode(json) as List<dynamic>;
  final pages = <PageTextChunks>[];
  for (var index = 0; index < raw.length; index++) {
    final page = raw[index] as Map<String, dynamic>;
    final words = (page['words'] as List<dynamic>).cast<List<dynamic>>();
    pages.add(
      PageTextChunks(
        pageNumber: index + 1,
        width: (page['w'] as num).toDouble(),
        height: (page['h'] as num).toDouble(),
        chunks: [
          for (final word in words)
            TextChunk(
              text: word[4] as String,
              left: (word[0] as num).toDouble(),
              top: (word[1] as num).toDouble(),
              right: (word[2] as num).toDouble(),
              bottom: (word[3] as num).toDouble(),
            ),
        ],
      ),
    );
  }
  return pages;
}
