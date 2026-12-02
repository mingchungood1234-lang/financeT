import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/offline_sync_queue.dart';

/// Bridges Flutter with Kotlin's FinanceNotificationListenerService & MainActivity.
class AndroidNotificationBridge {
  AndroidNotificationBridge(this._syncQueue);

  static const _methodChannel = MethodChannel('com.financet.app/native_bridge');
  static const _eventChannel = EventChannel('com.financet.app/notification_stream');

  final OfflineSyncQueue _syncQueue;
  StreamSubscription<dynamic>? _eventSub;

  Future<void> startListening() async {
    if (!Platform.isAndroid) return;

    // 1. Drain any notifications buffered in Kotlin while Flutter was terminated
    await drainNativeBuffer();

    // 2. Subscribe to real-time notification stream
    _eventSub?.cancel();
    _eventSub = _eventChannel.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        final payload = Map<String, dynamic>.from(event);
        _syncQueue.enqueue(
          endpoint: '/api/v1/ingest/notification',
          payload: payload,
        );
      }
    });
  }

  Future<void> drainNativeBuffer() async {
    if (!Platform.isAndroid) return;
    try {
      final pending = await _methodChannel
          .invokeListMethod<Map<dynamic, dynamic>>('drainPendingNativeNotifications');
      if (pending == null || pending.isEmpty) return;
      for (final item in pending) {
        await _syncQueue.enqueue(
          endpoint: '/api/v1/ingest/notification',
          payload: Map<String, dynamic>.from(item),
        );
      }
    } catch (_) {
      // Safe no-op on non-Android or before native channel is bound
    }
  }

  Future<bool> isNotificationAccessGranted() async {
    if (!Platform.isAndroid) return false;
    try {
      return await _methodChannel.invokeMethod<bool>('isNotificationAccessGranted') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openNotificationAccessSettings() async {
    if (!Platform.isAndroid) return;
    await _methodChannel.invokeMethod('openNotificationAccessSettings');
  }

  Future<bool> isBatteryOptimizationIgnored() async {
    if (!Platform.isAndroid) return true;
    try {
      return await _methodChannel.invokeMethod<bool>('isBatteryOptimizationIgnored') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestBatteryOptimizationExemption() async {
    if (!Platform.isAndroid) return;
    await _methodChannel.invokeMethod('requestBatteryOptimizationExemption');
  }

  Future<bool> launchAndroidApp(String packageName) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _methodChannel.invokeMethod<bool>(
            'launchAppByPackage',
            {'packageName': packageName},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _eventSub?.cancel();
  }
}

final notificationBridgeProvider = Provider<AndroidNotificationBridge>((ref) {
  final bridge = AndroidNotificationBridge(ref.watch(offlineSyncQueueProvider));
  ref.onDispose(bridge.dispose);
  return bridge;
});
