import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'run_api.dart';

/// Stores failed run saves locally and retries them on next launch.
class OfflineQueue {
  static const _key = 'offline_run_queue';

  static Future<void> enqueue(Map<String, dynamic> runData) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    raw.add(jsonEncode(runData));
    await prefs.setStringList(_key, raw);
  }

  static Future<List<Map<String, dynamic>>> pending() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    return raw.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Call once at app start (after login). Replays any queued runs.
  static Future<void> replayAll(RunApi api) async {
    final queue = await pending();
    if (queue.isEmpty) return;

    final succeeded = <int>[];
    for (int i = 0; i < queue.length; i++) {
      final d = queue[i];
      try {
        await api.createRun(
          startTimeUtc: DateTime.parse(d['startTimeUtc']),
          endTimeUtc: DateTime.parse(d['endTimeUtc']),
          durationSeconds: d['durationSeconds'] as int,
          distanceMeters: (d['distanceMeters'] as num).toDouble(),
          averagePaceSecondsPerKm: d['averagePaceSecondsPerKm'] != null
              ? (d['averagePaceSecondsPerKm'] as num).toDouble()
              : null,
          elevationGainMeters: d['elevationGainMeters'] != null
              ? (d['elevationGainMeters'] as num).toDouble()
              : null,
          routePointsJson: d['routePointsJson'] as String?,
          title: d['title'] as String?,
        );
        succeeded.add(i);
      } catch (_) {
        // Leave in queue — will retry next launch
      }
    }

    if (succeeded.length == queue.length) {
      await clear();
    } else if (succeeded.isNotEmpty) {
      // Remove only the ones that succeeded
      final remaining = <String>[];
      for (int i = 0; i < queue.length; i++) {
        if (!succeeded.contains(i)) remaining.add(jsonEncode(queue[i]));
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_key, remaining);
    }
  }
}
