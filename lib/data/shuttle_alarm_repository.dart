import 'dart:convert';

import 'package:hive_ce/hive.dart';

/// Persistence for enabled shuttle alarms, independent of the saved roster.
abstract class ShuttleAlarmStore {
  Future<Map<String, DateTime>> load();

  Future<void> save(Map<String, DateTime> alarms);
}

/// Hive-backed alarm storage. Only one alarm can be active per trip because
/// every alarm is a one-shot for the next occurrence.
class HiveShuttleAlarmStore implements ShuttleAlarmStore {
  HiveShuttleAlarmStore(this._box);

  static const String boxName = 'shuttle_alarms';
  static const String _alarmsKey = 'activeAlarms';

  final Box<String> _box;

  static Future<HiveShuttleAlarmStore> open() async {
    final box = await Hive.openBox<String>(boxName);
    return HiveShuttleAlarmStore(box);
  }

  @override
  Future<Map<String, DateTime>> load() async {
    final raw = _box.get(_alarmsKey);
    if (raw == null) return {};
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return {};
      final alarms = <String, DateTime>{};
      for (final entry in json.entries) {
        final epochMillis = entry.value;
        if (entry.key is! String || epochMillis is! num) continue;
        alarms[entry.key as String] = DateTime.fromMillisecondsSinceEpoch(
          epochMillis.toInt(),
          isUtc: true,
        );
      }
      return alarms;
    } catch (_) {
      return {};
    }
  }

  @override
  Future<void> save(Map<String, DateTime> alarms) async {
    if (alarms.isEmpty) {
      await _box.delete(_alarmsKey);
      return;
    }
    final json = <String, int>{
      for (final entry in alarms.entries)
        entry.key: entry.value.toUtc().millisecondsSinceEpoch,
    };
    await _box.put(_alarmsKey, jsonEncode(json));
  }
}
