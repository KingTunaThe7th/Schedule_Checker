import 'dart:convert';

import 'package:hive_ce/hive.dart';

import '../models/roster.dart';

/// Local persistence for the last imported roster.
///
/// Uses a single Hive box holding JSON, so there is no generated adapter /
/// build_runner step and the stored shape always matches the models.
class RosterRepository {
  RosterRepository(this._box);

  static const String boxName = 'roster';
  static const String _rosterKey = 'activeRoster';
  static const String _selectionKey = 'selectedPayrollNo';

  final Box<String> _box;

  static Future<RosterRepository> open() async {
    final box = await Hive.openBox<String>(boxName);
    return RosterRepository(box);
  }

  /// Returns the persisted roster, or `null` when nothing (or something
  /// unreadable) is stored.
  Roster? load() {
    final raw = _box.get(_rosterKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      return Roster.fromJson(Map<String, dynamic>.from(json));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(Roster roster) =>
      _box.put(_rosterKey, jsonEncode(roster.toJson()));

  String? get selectedPayrollNo => _box.get(_selectionKey);

  Future<void> saveSelection(String? payrollNo) async {
    if (payrollNo == null || payrollNo.isEmpty) {
      await _box.delete(_selectionKey);
    } else {
      await _box.put(_selectionKey, payrollNo);
    }
  }

  Future<void> clear() async {
    await _box.delete(_rosterKey);
    await _box.delete(_selectionKey);
  }

  Future<void> close() => _box.close();
}
