import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/clash_ffi.dart';

enum ConnectionStatus { disconnected, connecting, connected, error }

final clashEngineProvider = Provider<ClashEngine>((ref) => ClashEngine.instance);

/// Drives connect/disconnect. The actual TUN setup on Android happens in
/// Kotlin (VpnCoreService) before this calls into the Go engine — see
/// PlatformVpnBridge in core/.
class ConnectionController extends Notifier<ConnectionStatus> {
  @override
  ConnectionStatus build() => ConnectionStatus.disconnected;

  Future<void> connect(String activeProfileYaml) async {
    if (state == ConnectionStatus.connecting) return;
    state = ConnectionStatus.connecting;
    try {
      ref.read(clashEngineProvider).start(activeProfileYaml);
      state = ConnectionStatus.connected;
    } catch (_) {
      state = ConnectionStatus.error;
    }
  }

  void disconnect() {
    ref.read(clashEngineProvider).stop();
    state = ConnectionStatus.disconnected;
  }
}

final connectionControllerProvider =
    NotifierProvider<ConnectionController, ConnectionStatus>(ConnectionController.new);

class TrafficSample {
  const TrafficSample({this.upBytesPerSec = 0, this.downBytesPerSec = 0});
  final int upBytesPerSec;
  final int downBytesPerSec;
}

/// Battery policy: NO background polling, ever. [refresh] is called
/// explicitly (pull-to-refresh, or once when a screen opens). [liveMode]
/// is opt-in and must be started/stopped by the screen that owns it —
/// it should never outlive that screen's lifecycle.
class TrafficController extends Notifier<TrafficSample> {
  Timer? _liveTimer;

  @override
  TrafficSample build() {
    ref.onDispose(() => _liveTimer?.cancel());
    return const TrafficSample();
  }

  void refresh() {
    final raw = ref.read(clashEngineProvider).trafficJson();
    final map = jsonDecode(raw) as Map<String, dynamic>;
    state = TrafficSample(
      upBytesPerSec: (map['up'] as num?)?.toInt() ?? 0,
      downBytesPerSec: (map['down'] as num?)?.toInt() ?? 0,
    );
  }

  /// Call from the Stats/Home screen's initState, e.g.:
  ///   ref.read(trafficControllerProvider.notifier).startLiveMode();
  /// and cancel it from dispose() with [stopLiveMode]. 3s is a deliberate
  /// floor — anything faster measurably increases wake-ups for very
  /// little extra information on a phone screen.
  void startLiveMode({Duration interval = const Duration(seconds: 3)}) {
    _liveTimer?.cancel();
    refresh();
    _liveTimer = Timer.periodic(interval, (_) => refresh());
  }

  void stopLiveMode() {
    _liveTimer?.cancel();
    _liveTimer = null;
  }
}

final trafficControllerProvider =
    NotifierProvider<TrafficController, TrafficSample>(TrafficController.new);
