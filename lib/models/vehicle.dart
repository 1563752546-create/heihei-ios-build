/// 车辆状态。
///
/// 字段严格对应 2025 博越 L 锦绣版（1.5T 汽油）的已确认能力：
/// 无动力电池电量、无充电状态；含座椅加热/通风与电动尾门。
class VehicleState {
  final bool locked;
  final bool acOn;
  final bool engineOn;
  final bool defrost;
  final bool seatHeating;
  final bool seatVentilation;
  final bool trunkOpen;
  final bool walkAwayLock;
  final bool approachUnlock;
  final double temperature;
  final int fanLevel;
  final int rangeKm;
  final int odometerKm;
  final int fuelPercent;
  final String parkedAt;
  final String updatedAt;

  const VehicleState({
    required this.locked,
    required this.acOn,
    required this.engineOn,
    required this.defrost,
    required this.seatHeating,
    required this.seatVentilation,
    required this.trunkOpen,
    required this.walkAwayLock,
    required this.approachUnlock,
    required this.temperature,
    required this.fanLevel,
    required this.rangeKm,
    required this.odometerKm,
    required this.fuelPercent,
    required this.parkedAt,
    required this.updatedAt,
  });

  VehicleState copyWith({
    bool? locked,
    bool? acOn,
    bool? engineOn,
    bool? defrost,
    bool? seatHeating,
    bool? seatVentilation,
    bool? trunkOpen,
    bool? walkAwayLock,
    bool? approachUnlock,
    double? temperature,
    int? fanLevel,
    int? rangeKm,
    int? odometerKm,
    int? fuelPercent,
    String? parkedAt,
    String? updatedAt,
  }) {
    return VehicleState(
      locked: locked ?? this.locked,
      acOn: acOn ?? this.acOn,
      engineOn: engineOn ?? this.engineOn,
      defrost: defrost ?? this.defrost,
      seatHeating: seatHeating ?? this.seatHeating,
      seatVentilation: seatVentilation ?? this.seatVentilation,
      trunkOpen: trunkOpen ?? this.trunkOpen,
      walkAwayLock: walkAwayLock ?? this.walkAwayLock,
      approachUnlock: approachUnlock ?? this.approachUnlock,
      temperature: temperature ?? this.temperature,
      fanLevel: fanLevel ?? this.fanLevel,
      rangeKm: rangeKm ?? this.rangeKm,
      odometerKm: odometerKm ?? this.odometerKm,
      fuelPercent: fuelPercent ?? this.fuelPercent,
      parkedAt: parkedAt ?? this.parkedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ControlResult {
  final bool success;
  final String message;
  const ControlResult(this.success, this.message);
}
