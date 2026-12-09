import '../models/roster.dart';

/// Reads a roster out of a PDF file.
///
/// Kept as an interface so the UI/state layer never touches PDF libraries and
/// can be tested with a fake importer.
abstract class RosterImporter {
  Future<Roster> importRoster({
    required String filePath,
    required String fileName,
  });
}
