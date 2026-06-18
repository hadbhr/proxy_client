import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform_vpn_bridge.dart';
import '../../providers/clash_providers.dart';
import '../../providers/profiles_provider.dart';
import '../../ui/theme/app_theme.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  // Keep a small rolling list for the traffic graph (last 20 samples).
  final List<double> _upHistory = List.filled(20, 0);
  final List<double> _downHistory = List.filled(20, 0);

  @override
  void initState() {
    super.initState();
    // Start live traffic updates while this screen is visible.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(trafficControllerProvider.notifier).startLiveMode();
    });
    // Set up the Kotlin VPN callback once.
    PlatformVpnBridge.listenForTunFd();
  }

  @override
  void dispose() {
    ref.read(trafficControllerProvider.notifier).stopLiveMode();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(connectionControllerProvider);
    final traffic = ref.watch(trafficControllerProvider);
    final profilesAsync = ref.watch(profilesProvider);
    final activeProfile = profilesAsync.valueOrNull?.activeProfile;

    // Push new traffic samples into the rolling history.
    _upHistory.add(traffic.upBytesPerSec.toDouble());
    if (_upHistory.length > 20) _upHistory.removeAt(0);
    _downHistory.add(traffic.downBytesPerSec.toDouble());
    if (_downHistory.length > 20) _downHistory.removeAt(0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ProxyClient'),
        actions: [
          if (status == ConnectionStatus.connected)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Chip(
                label: const Text('Connected',
                    style: TextStyle(
                        color: AppColors.connected, fontSize: 12)),
                backgroundColor: AppColors.connected.withOpacity(0.12),
                side: BorderSide.none,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        children: [
          const SizedBox(height: 12),
          _ConnectToggle(
            status: status,
            activeProfileName: activeProfile?.name,
            onTap: () => _handleConnectTap(context, status, activeProfile?.rawYaml),
          ),
          const SizedBox(height: 24),
          if (status == ConnectionStatus.connected) ...[
            _TrafficCard(
              upHistory: _upHistory,
              downHistory: _downHistory,
              current: traffic,
            ),
            const SizedBox(height: 16),
          ],
          if (activeProfile == null)
            const _EmptyState(),
        ],
      ),
    );
  }

  Future<void> _handleConnectTap(
      BuildContext context, ConnectionStatus status, String? yaml) async {
    if (status == ConnectionStatus.connected ||
        status == ConnectionStatus.connecting) {
      ref.read(connectionControllerProvider.notifier).disconnect();
      if (Platform.isAndroid) {
        await PlatformVpnBridge.requestDisconnect();
      }
      return;
    }

    if (yaml == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a profile first')),
      );
      return;
    }

    if (Platform.isAndroid) {
      // Kotlin establishes TUN and calls back → platform_vpn_bridge.dart
      // forwards the fd to ClashEngine.setTunFd.
      await PlatformVpnBridge.requestConnect();
    }

    // On Windows the Go engine opens its own TUN (Wintun) — just start it.
    await ref.read(connectionControllerProvider.notifier).connect(yaml);
  }
}

// ─── Connect toggle ──────────────────────────────────────────────────────────

class _ConnectToggle extends StatelessWidget {
  const _ConnectToggle({
    required this.status,
    required this.activeProfileName,
    required this.onTap,
  });
  final ConnectionStatus status;
  final String? activeProfileName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isOn = status == ConnectionStatus.connected;
    final isLoading = status == ConnectionStatus.connecting;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          color: AppColors.surfaceHigh,
          border: Border.all(
            color: isOn ? AppColors.connected.withOpacity(0.4) : AppColors.border,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOn
                    ? AppColors.connected.withOpacity(0.15)
                    : AppColors.border,
                border: Border.all(
                  color: isOn ? AppColors.connected : AppColors.textSecondary,
                  width: 2,
                ),
              ),
              child: isLoading
                  ? const Padding(
                      padding: EdgeInsets.all(22),
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.accent),
                    )
                  : Icon(
                      Icons.power_settings_new_rounded,
                      size: 36,
                      color: isOn ? AppColors.connected : AppColors.textSecondary,
                    ),
            ),
            const SizedBox(height: 20),
            Text(
              isOn ? 'Tap to disconnect' : 'Tap to connect',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              activeProfileName != null
                  ? 'Profile: $activeProfileName'
                  : 'No profile selected',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Traffic card ────────────────────────────────────────────────────────────

class _TrafficCard extends StatelessWidget {
  const _TrafficCard({
    required this.upHistory,
    required this.downHistory,
    required this.current,
  });
  final List<double> upHistory;
  final List<double> downHistory;
  final TrafficSample current;

  String _fmt(int bytes) {
    if (bytes < 1024) return '$bytes B/s';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB/s';
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB/s';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Stat(
                  label: '↑ Upload',
                  value: _fmt(current.upBytesPerSec),
                  color: AppColors.accent),
              _Stat(
                  label: '↓ Download',
                  value: _fmt(current.downBytesPerSec),
                  color: AppColors.connected),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 80,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  _line(upHistory, AppColors.accent),
                  _line(downHistory, AppColors.connected),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  LineChartBarData _line(List<double> data, Color color) {
    return LineChartBarData(
      spots: data
          .asMap()
          .entries
          .map((e) => FlSpot(e.key.toDouble(), e.value))
          .toList(),
      isCurved: true,
      color: color,
      barWidth: 1.5,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
          show: true, color: color.withOpacity(0.08)),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.labelSmall),
      const SizedBox(height: 4),
      Text(value,
          style: TextStyle(
              color: color, fontSize: 18, fontWeight: FontWeight.w700)),
    ]);
  }
}

// ─── Empty state ─────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Icon(Icons.folder_open_outlined,
              size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 16),
          Text('No profile selected',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('Go to Profiles and add a subscription link to get started.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}