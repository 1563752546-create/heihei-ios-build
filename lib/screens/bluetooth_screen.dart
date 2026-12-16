import 'dart:async';

import 'package:flutter/material.dart';

import '../services/vehicle_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class BluetoothScreen extends StatefulWidget {
  const BluetoothScreen({super.key});
  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> {
  final _ble = MockBleService();
  List<BleDevice> _devices = [];
  bool _scanning = false;
  bool _nearbyEnabled = false;

  Future<void> _scan() async {
    setState(() => _scanning = true);
    try {
      final devices = await _ble.scan();
      if (mounted) setState(() => _devices = devices);
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          const Text('蓝牙钥匙',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('靠近车辆，无感解锁',
              style: TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 22),
          const DemoBanner(),
          _keyCard(),
          const SizedBox(height: 24),
          SectionTitle('附近设备',
              action: _scanning ? '扫描中…' : '重新扫描',
              onAction: _scanning ? null : _scan),
          if (_devices.isEmpty)
            const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()))
          else
            ..._devices.map((device) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                          color: AppTheme.accentSoft,
                          borderRadius: BorderRadius.circular(14)),
                      child:
                          const Icon(Icons.bluetooth, color: AppTheme.accent),
                    ),
                    title: Text(device.name,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${device.type} · ${device.signal} · ${device.rssi} dBm',
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary)),
                    trailing: TextButton(
                        onPressed: () => _connect(device),
                        child: const Text('配对')),
                  ),
                )),
          const SizedBox(height: 12),
          _settingTile(Icons.sensors_rounded, '靠近自动解锁', '进入车辆范围后自动解锁',
              _nearbyEnabled, (v) => setState(() => _nearbyEnabled = v)),
          _settingTile(Icons.directions_walk_rounded, '离开自动落锁', '远离车辆后自动上锁',
              true, (_) {}),
          _settingTile(Icons.health_and_safety_outlined, '后台保活', '保持蓝牙钥匙服务运行',
              true, (_) {}),
        ],
      );

  Widget _keyCard() => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF3A2029), Color(0xFF1B1B24)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.accent.withValues(alpha: .25)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.key_rounded,
                    size: 28, color: Colors.white)),
            const SizedBox(width: 14),
            const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('HeiHei 数字钥匙',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  SizedBox(height: 4),
                  Text('博越 L · 主驾驶员',
                      style: TextStyle(
                          fontSize: 12, color: AppTheme.textSecondary)),
                ]),
            const Spacer(),
            StatusPill(
                icon: Icons.circle, text: '待连接', color: AppTheme.textSecondary),
          ]),
          const SizedBox(height: 22),
          const Text('未检测到钥匙连接',
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
          const SizedBox(height: 4),
          const Text('请靠近车辆并打开蓝牙',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _settingTile(IconData icon, String title, String subtitle, bool value,
          ValueChanged<bool> onChanged) =>
      Card(
        margin: const EdgeInsets.only(top: 10),
        child: SwitchListTile(
          contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
          secondary: Icon(icon, color: AppTheme.textSecondary),
          title: Text(title,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle,
              style:
                  const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
          value: value,
          onChanged: onChanged,
        ),
      );

  void _connect(BleDevice device) {
    unawaited(showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      showDragHandle: true,
      builder: (_) => const Padding(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 36),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.info_outline, size: 34, color: AppTheme.accent),
          SizedBox(height: 12),
          Text('协议接入待完成',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          SizedBox(height: 8),
          Text('已预留 BLE 扫描和配对入口。接入 RPA / DK15 握手后即可进行真实连接。',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary)),
        ]),
      ),
    ));
  }
}
