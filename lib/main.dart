import 'package:flutter/material.dart';

import 'models/vehicle.dart';
import 'screens/bluetooth_screen.dart';
import 'screens/home_screen.dart';
import 'screens/trips_screen.dart';
import 'screens/settings_screen.dart';
import 'services/debug_controller.dart';
import 'services/vehicle_service.dart';
import 'theme.dart';

void main() => runApp(const HeiHeiApp());

class HeiHeiApp extends StatefulWidget {
  const HeiHeiApp({super.key});

  @override
  State<HeiHeiApp> createState() => _HeiHeiAppState();
}

class _HeiHeiAppState extends State<HeiHeiApp> {
  final VehicleService _service = DemoVehicleService();
  final DebugController _debug = DebugController();
  int _index = 0;
  bool _busy = false;

  Future<void> _run(Future<ControlResult> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await action();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(result.message),
              duration: const Duration(seconds: 2)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(service: _service, busy: _busy, run: _run),
      const BluetoothScreen(),
      const TripsScreen(),
      SettingsScreen(debug: _debug),
    ];
    return MaterialApp(
      title: 'HeiHei的博越L助手',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Scaffold(
        body: SafeArea(
          bottom: false,
          child: IndexedStack(index: _index, children: pages),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (value) => setState(() => _index = value),
          backgroundColor: AppTheme.surface,
          indicatorColor: AppTheme.accentSoft,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.directions_car_outlined),
                selectedIcon:
                    Icon(Icons.directions_car, color: AppTheme.accent),
                label: '车辆'),
            NavigationDestination(
                icon: Icon(Icons.bluetooth_outlined),
                selectedIcon: Icon(Icons.bluetooth, color: AppTheme.accent),
                label: '钥匙'),
            NavigationDestination(
                icon: Icon(Icons.route_outlined),
                selectedIcon: Icon(Icons.route, color: AppTheme.accent),
                label: '行程'),
            NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings, color: AppTheme.accent),
                label: '我的'),
          ],
        ),
      ),
    );
  }
}
