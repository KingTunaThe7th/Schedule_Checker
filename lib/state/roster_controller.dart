import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/roster_repository.dart';
import '../models/employee.dart';
import '../models/roster.dart';
import '../parsing/parse_exception.dart';
import '../parsing/roster_importer.dart';

/// Owns the app state: the imported [Roster], the current selection and the
/// last error. Exposed to the widget tree with [ListenableBuilder], so no
/// third-party state-management package is required.
class RosterController extends ChangeNotifier {
  /// [repository] persists the roster locally, [importer] turns a PDF file into
  /// a [Roster].
  RosterController(this._repository, this._importer);

  final RosterRepository _repository;
  final RosterImporter _importer;

  Roster? _roster;
  bool _isLoading = true;
  bool _isImporting = false;
  String? _errorMessage;
  String? _errorDetails;
  String? _selectedPayrollNo;
  String? _comparePayrollNo;
  String? _lastAttemptedPath;
  String? _lastAttemptedName;

  Roster? get roster => _roster;
  bool get isLoading => _isLoading;
  bool get isImporting => _isImporting;
  String? get errorMessage => _errorMessage;
  String? get errorDetails => _errorDetails;
  String? get selectedPayrollNo => _selectedPayrollNo;
  String? get comparePayrollNo => _comparePayrollNo;
  bool get hasRoster => _roster != null;
  bool get canRetry => _lastAttemptedPath != null;

  /// True when the roster has at least two employees to put side by side.
  bool get canCompare => (_roster?.employees.length ?? 0) > 1;

  Employee? get selectedEmployee {
    final roster = _roster;
    if (roster == null || roster.employees.isEmpty) return null;
    return roster.byPayrollNo(_selectedPayrollNo) ??
        roster.sortedEmployees.first;
  }

  /// The employee compared with [selectedEmployee], or `null` when the
  /// comparison view is closed (or the stored selection is stale).
  Employee? get compareEmployee {
    final roster = _roster;
    final payrollNo = _comparePayrollNo;
    if (roster == null || payrollNo == null) return null;
    final candidate = roster.byPayrollNo(payrollNo);
    if (candidate == null) return null;
    final primary = selectedEmployee;
    if (primary != null && primary.payrollNo == candidate.payrollNo) {
      return null;
    }
    return candidate;
  }

  bool get isComparing => compareEmployee != null;

  /// Restores the schedule saved by the previous session.
  Future<void> bootstrap() async {
    try {
      _roster = _repository.load();
      _selectedPayrollNo = _repository.selectedPayrollNo;
      _comparePayrollNo = _repository.comparePayrollNo;
      _ensureSelection();
      _ensureComparison();
    } catch (error) {
      _errorMessage = 'Could not restore the saved roster.';
      _errorDetails = '$error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Opens the system file picker (PDF only) and imports the chosen roster.
  Future<void> pickAndImport() async {
    if (_isImporting) return;
    PlatformFile? picked;
    try {
      picked = await FilePicker.pickFile(
        dialogTitle: 'Select the monthly roster PDF',
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
    } catch (error) {
      _errorMessage = 'Could not open the file picker.';
      _errorDetails = '$error';
      notifyListeners();
      return;
    }
    if (picked == null) return;

    final path = picked.path;
    if (path == null || path.isEmpty) {
      _errorMessage = 'The selected file could not be opened.';
      _errorDetails = 'No local path was returned for "${picked.name}".';
      notifyListeners();
      return;
    }
    await importFromPath(path, displayName: picked.name);
  }

  /// Parses [path]; the previous roster is kept untouched when parsing fails.
  Future<void> importFromPath(String path, {String? displayName}) async {
    if (_isImporting) return;
    _lastAttemptedPath = path;
    _lastAttemptedName = displayName ?? _fileNameOf(path);

    _isImporting = true;
    _errorMessage = null;
    _errorDetails = null;
    notifyListeners();

    try {
      final fileName = _lastAttemptedName ?? _fileNameOf(path);
      final readablePath = await _copyIntoAppStorage(path, fileName);
      _lastAttemptedPath = readablePath;

      final roster = await _importer.importRoster(
        filePath: readablePath,
        fileName: fileName,
      );

      _roster = roster;
      _selectedPayrollNo = roster.byPayrollNo(_selectedPayrollNo)?.payrollNo;
      _ensureSelection();
      _ensureComparison();
      await _repository.save(roster);
      await _repository.saveSelection(_selectedPayrollNo);
      await _repository.saveCompareSelection(_comparePayrollNo);
    } on RosterParseException catch (error) {
      _errorMessage = error.message;
      _errorDetails = error.details;
    } catch (error) {
      _errorMessage = 'Something went wrong while reading the PDF.';
      _errorDetails = '$error';
    } finally {
      _isImporting = false;
      notifyListeners();
    }
  }

  Future<void> retryLastImport() async {
    final path = _lastAttemptedPath;
    if (path == null) return;
    await importFromPath(path, displayName: _lastAttemptedName);
  }

  void selectEmployee(String? payrollNo) {
    if (payrollNo == null || payrollNo == _selectedPayrollNo) return;
    // Picking the compared employee as the main one swaps the two sides instead
    // of showing the same person twice.
    if (payrollNo == _comparePayrollNo) {
      _comparePayrollNo = _selectedPayrollNo;
      unawaited(_repository.saveCompareSelection(_comparePayrollNo));
    }
    _selectedPayrollNo = payrollNo;
    unawaited(_repository.saveSelection(payrollNo));
    notifyListeners();
  }

  /// Sets (or clears, with `null`) the employee shown next to the main one.
  void selectCompareEmployee(String? payrollNo) {
    if (payrollNo == _selectedPayrollNo) return;
    if (_comparePayrollNo == payrollNo) return;
    _comparePayrollNo = payrollNo;
    unawaited(_repository.saveCompareSelection(payrollNo));
    notifyListeners();
  }

  /// Opens the comparison with the first other employee, or closes it when it
  /// is already open.
  void toggleCompare() {
    if (_comparePayrollNo != null) {
      selectCompareEmployee(null);
      return;
    }
    final roster = _roster;
    final primary = selectedEmployee;
    if (roster == null || primary == null) return;
    for (final employee in roster.sortedEmployees) {
      if (employee.payrollNo != primary.payrollNo) {
        selectCompareEmployee(employee.payrollNo);
        return;
      }
    }
  }

  /// Swaps the left and right sides of the comparison.
  void swapComparison() {
    final primary = selectedEmployee;
    final other = compareEmployee;
    if (primary == null || other == null) return;
    _selectedPayrollNo = other.payrollNo;
    _comparePayrollNo = primary.payrollNo;
    unawaited(_repository.saveSelection(_selectedPayrollNo));
    unawaited(_repository.saveCompareSelection(_comparePayrollNo));
    notifyListeners();
  }

  void dismissError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _errorDetails = null;
    notifyListeners();
  }

  Future<void> clearRoster() async {
    await _repository.clear();
    _roster = null;
    _selectedPayrollNo = null;
    _comparePayrollNo = null;
    _errorMessage = null;
    _errorDetails = null;
    _lastAttemptedPath = null;
    _lastAttemptedName = null;
    notifyListeners();
  }

  void _ensureSelection() {
    final roster = _roster;
    if (roster == null || roster.employees.isEmpty) {
      _selectedPayrollNo = null;
      return;
    }
    if (roster.byPayrollNo(_selectedPayrollNo) == null) {
      _selectedPayrollNo = roster.sortedEmployees.first.payrollNo;
    }
  }

  /// Drops the comparison when the stored employee is gone or is now the main
  /// selection (e.g. after importing a different roster).
  void _ensureComparison() {
    final payrollNo = _comparePayrollNo;
    if (payrollNo == null) return;
    final primary = selectedEmployee;
    if (_roster?.byPayrollNo(payrollNo) == null ||
        primary == null ||
        primary.payrollNo == payrollNo) {
      _comparePayrollNo = null;
    }
  }

  /// Copies the picked PDF into the app documents directory so the roster stays
  /// re-readable after the temporary picker file disappears.
  Future<String> _copyIntoAppStorage(String path, String fileName) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final targetDir = Directory('${directory.path}/rosters');
      if (!targetDir.existsSync()) {
        targetDir.createSync(recursive: true);
      }
      final safeName = fileName.replaceAll(RegExp(r'[^\w.\- ]'), '_');
      final target = File(
        '${targetDir.path}/${DateTime.now().millisecondsSinceEpoch}_$safeName',
      );
      await File(path).copy(target.path);
      return target.path;
    } catch (_) {
      // Falling back to the original path is fine for local file sources.
      return path;
    }
  }

  static String _fileNameOf(String path) {
    final normalized = path.replaceAll('\\', '/');
    return normalized.substring(normalized.lastIndexOf('/') + 1);
  }
}
