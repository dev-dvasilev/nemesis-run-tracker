import 'dart:io' show Platform;
import 'package:flutter/services.dart';

/// Bridges Flutter ↔ Apple Watch via WatchConnectivity (iOS only).
/// On Android the methods are no-ops.
class WatchService {
  static const _channel = MethodChannel('nemesis/watch');
  static bool _handlerRegistered = false;

  /// True if an Apple Watch is paired with this iPhone.
  static Future<bool> get isPaired async {
    if (!Platform.isIOS) return false;
    try {
      return await _channel.invokeMethod<bool>('isPaired') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// True if the watch app is reachable right now (watch screen on, app open).
  static Future<bool> get isReachable async {
    if (!Platform.isIOS) return false;
    try {
      return await _channel.invokeMethod<bool>('isReachable') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Send today's planned workout to the watch face.
  /// Pass null to clear the watch (rest day / no plan).
  static Future<void> sendTodayWorkout({
    required String type,
    required double distanceKm,
    required String pace,
    required String description,
  }) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod('sendWorkout', {
        'type':        type,
        'distanceKm':  distanceKm,
        'pace':        pace,
        'description': description,
      });
    } catch (_) {}
  }

  /// Clear the watch workout display (rest day).
  static Future<void> clearWorkout() async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod('sendWorkout', null);
    } catch (_) {}
  }

  /// Push live run stats to the watch HUD every second.
  static Future<void> sendLiveStats({
    required int    elapsedSeconds,
    required double distanceKm,
    required String pace,
    required bool   isRunning,
  }) async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod('updateStats', {
        'elapsed':   elapsedSeconds,
        'distance':  distanceKm,
        'pace':      pace,
        'isRunning': isRunning,
      });
    } catch (_) {}
  }

  /// Register a handler for watch-initiated events:
  /// "startRun", "pauseRun", "stopRun"
  static void setEventHandler(Future<void> Function(String action) handler) {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async => handler(call.method));
  }
}
