import 'dart:math';

import '../models/vehicle.dart';

/// 车控服务接口。当前实现为本地演示，后续可替换为吉利云或 BLE 协议实现。
///
/// 方法集合与 `vehicle_profile.dart` 的锦绣版白名单对齐：不含充电/外放电/
/// 滑门等本车型不支持的能力。
abstract interface class VehicleService {
  VehicleState get state;
  Future<ControlResult> refresh();
  Future<ControlResult> setLocked(bool value);
  Future<ControlResult> setAc(bool value);
  Future<ControlResult> setEngine(bool value);
  Future<ControlResult> setDefrost(bool value);
  Future<ControlResult> setSeatHeating(bool value);
  Future<ControlResult> setSeatVentilation(bool value);
  Future<ControlResult> setTrunk(bool value);
  Future<ControlResult> setWalkAwayLock(bool value);
  Future<ControlResult> setApproachUnlock(bool value);
  Future<ControlResult> flashAndHonk();
  Future<ControlResult> findVehicle();
  Future<ControlResult> setTemperature(double value);
  Future<ControlResult> setFanLevel(int value);
}

class DemoVehicleService implements VehicleService {
  static const _initial = VehicleState(
    locked: true,
    acOn: false,
    engineOn: false,
    defrost: false,
    seatHeating: false,
    seatVentilation: false,
    trunkOpen: false,
    walkAwayLock: true,
    approachUnlock: true,
    temperature: 22,
    fanLevel: 2,
    rangeKm: 526,
    odometerKm: 12860,
    fuelPercent: 72,
    parkedAt: '公司地下停车场 B2',
    updatedAt: '刚刚更新',
  );

  @override
  VehicleState state = _initial;

  Future<ControlResult> _update(VehicleState next, String message) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    state = next;
    return ControlResult(true, message);
  }

  @override
  Future<ControlResult> refresh() => _update(state, '车辆状态已更新');

  @override
  Future<ControlResult> setLocked(bool value) =>
      _update(state.copyWith(locked: value), value ? '车门已上锁' : '车门已解锁');

  @override
  Future<ControlResult> setAc(bool value) =>
      _update(state.copyWith(acOn: value), value ? '空调已开启' : '空调已关闭');

  @override
  Future<ControlResult> setEngine(bool value) =>
      _update(state.copyWith(engineOn: value), value ? '引擎已启动' : '引擎已关闭');

  @override
  Future<ControlResult> setDefrost(bool value) =>
      _update(state.copyWith(defrost: value), value ? '前挡除霜已开启' : '前挡除霜已关闭');

  @override
  Future<ControlResult> setSeatHeating(bool value) => _update(
      state.copyWith(seatHeating: value), value ? '座椅加热已开启' : '座椅加热已关闭');

  @override
  Future<ControlResult> setSeatVentilation(bool value) => _update(
      state.copyWith(seatVentilation: value),
      value ? '座椅通风已开启' : '座椅通风已关闭');

  @override
  Future<ControlResult> setTrunk(bool value) =>
      _update(state.copyWith(trunkOpen: value), value ? '尾门已开启' : '尾门已关闭');

  @override
  Future<ControlResult> setWalkAwayLock(bool value) => _update(
      state.copyWith(walkAwayLock: value),
      value ? '离车自动闭锁已开启' : '离车自动闭锁已关闭');

  @override
  Future<ControlResult> setApproachUnlock(bool value) => _update(
      state.copyWith(approachUnlock: value),
      value ? '靠近自动解锁已开启' : '靠近自动解锁已关闭');

  @override
  Future<ControlResult> flashAndHonk() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    return const ControlResult(true, '已闪灯鸣笛（演示）');
  }

  @override
  Future<ControlResult> findVehicle() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    return const ControlResult(true, '已触发寻车闪灯（演示）');
  }

  @override
  Future<ControlResult> setTemperature(double value) {
    final safe = (value * 2).round() / 2;
    return _update(state.copyWith(temperature: safe), '温度已设为 $safe°C');
  }

  @override
  Future<ControlResult> setFanLevel(int value) {
    final safe = value.clamp(1, 5);
    return _update(state.copyWith(fanLevel: safe), '风量已调至 $safe 档');
  }
}

class MockBleService {
  bool get isConnected => false;
  Future<List<BleDevice>> scan() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    return const [
      BleDevice('HeiHei · 博越L', 'BLE-RPA', -52),
      BleDevice('Geely DK15', '数字钥匙', -71),
    ];
  }
}

class BleDevice {
  final String name;
  final String type;
  final int rssi;
  const BleDevice(this.name, this.type, this.rssi);
  String get signal => rssi > -60 ? '信号强' : '信号一般';
}

class MockTripService {
  static final _random = Random(7);
  static final trips = List.generate(
      8,
      (i) => Trip(
            date: '12/${13 - i}',
            title: i == 0 ? '公司 → 家' : '日常通勤',
            distance: 18.5 + _random.nextDouble() * 24,
            energy: 6.2 + _random.nextDouble() * 4,
            duration: '${32 + _random.nextInt(24)} 分钟',
          ));
}

class Trip {
  final String date;
  final String title;
  final double distance;
  final double energy;
  final String duration;
  const Trip(
      {required this.date,
      required this.title,
      required this.distance,
      required this.energy,
      required this.duration});
}
