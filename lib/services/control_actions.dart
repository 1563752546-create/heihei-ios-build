/// 车控 action 协议字典，来自 MOLO 2.0.87 (Dart AOT) 的字符串与别名还原。
///
/// 这是「全车型」字典，仅用于协议审计、别名规范化与离线参考，**不代表本 App
/// 支持这些能力**。具体车型支持什么由 `vehicle_profile.dart` 的白名单决定；
/// App 运行时只读取白名单，不会遍历这份字典去暴露功能。
///
/// 保留全量字典的价值在于：真机探测到新 action 时，可直接查这里拿到规范 id
/// 与别名映射，无需重新逆向。此模块不会发送任何请求。
library;

/// action 类别。
enum ControlActionCategory {
  doorLock('门锁'),
  trunk('尾门'),
  window('车窗/天窗'),
  climate('空调'),
  engine('引擎'),
  lightSign('灯光/鸣笛/寻车'),
  seat('座椅/方向盘'),
  charge('充电（新能源）'),
  discharge('外放电（新能源）'),
  sliding('滑门（MPV）'),
  hood('引擎盖');

  const ControlActionCategory(this.label);
  final String label;
}

/// 一个车控 action 的描述。
class ControlActionSpec {
  final String id;
  final ControlActionCategory category;
  final String label;

  /// 是否属于高风险操作，UI 层应要求二次确认。
  final bool needsConfirmation;

  const ControlActionSpec({
    required this.id,
    required this.category,
    required this.label,
    this.needsConfirmation = false,
  });

  Map<String, Object?> toJson() => {
        'id': id,
        'category': category.name,
        'label': label,
        'needsConfirmation': needsConfirmation,
      };
}

const List<ControlActionSpec> _specs = [
  // 门锁
  ControlActionSpec(
      id: 'lock',
      category: ControlActionCategory.doorLock,
      label: '闭锁'),
  ControlActionSpec(
      id: 'unlock',
      category: ControlActionCategory.doorLock,
      label: '解锁'),
  ControlActionSpec(
      id: 'door_lock',
      category: ControlActionCategory.doorLock,
      label: '门锁开关'),
  ControlActionSpec(
      id: 'private_lock',
      category: ControlActionCategory.doorLock,
      label: '隐私闭锁'),
  ControlActionSpec(
      id: 'private_lock_on',
      category: ControlActionCategory.doorLock,
      label: '隐私闭锁开'),
  ControlActionSpec(
      id: 'private_lock_off',
      category: ControlActionCategory.doorLock,
      label: '隐私闭锁关'),
  ControlActionSpec(
      id: 'walk_away_lock',
      category: ControlActionCategory.doorLock,
      label: '离开闭锁'),
  ControlActionSpec(
      id: 'approach_unlock',
      category: ControlActionCategory.doorLock,
      label: '靠近解锁'),
  // 尾门
  ControlActionSpec(
      id: 'trunk',
      category: ControlActionCategory.trunk,
      label: '尾门'),
  ControlActionSpec(
      id: 'trunk_open',
      category: ControlActionCategory.trunk,
      label: '开尾门'),
  ControlActionSpec(
      id: 'trunk_close',
      category: ControlActionCategory.trunk,
      label: '关尾门'),
  ControlActionSpec(
      id: 'trunk_lock',
      category: ControlActionCategory.trunk,
      label: '锁尾门'),
  ControlActionSpec(
      id: 'trunk_unlock',
      category: ControlActionCategory.trunk,
      label: '解锁尾门'),
  ControlActionSpec(
      id: 'front_trunk',
      category: ControlActionCategory.trunk,
      label: '前备箱'),
  ControlActionSpec(
      id: 'remote_trunk_open',
      category: ControlActionCategory.trunk,
      label: '远程开尾门'),
  ControlActionSpec(
      id: 'remote_trunk_unlock',
      category: ControlActionCategory.trunk,
      label: '远程解锁尾门'),
  // 车窗/天窗
  ControlActionSpec(
      id: 'window_open',
      category: ControlActionCategory.window,
      label: '开车窗'),
  ControlActionSpec(
      id: 'window_close',
      category: ControlActionCategory.window,
      label: '关车窗'),
  ControlActionSpec(
      id: 'window_vent',
      category: ControlActionCategory.window,
      label: '车窗通风'),
  ControlActionSpec(
      id: 'window_all',
      category: ControlActionCategory.window,
      label: '全部车窗'),
  ControlActionSpec(
      id: 'remote_window_open',
      category: ControlActionCategory.window,
      label: '远程开车窗'),
  ControlActionSpec(
      id: 'remote_window_close',
      category: ControlActionCategory.window,
      label: '远程关车窗'),
  ControlActionSpec(
      id: 'remote_window_ventilate',
      category: ControlActionCategory.window,
      label: '远程车窗通风'),
  // 空调
  ControlActionSpec(
      id: 'climate',
      category: ControlActionCategory.climate,
      label: '空调'),
  ControlActionSpec(
      id: 'climate_on',
      category: ControlActionCategory.climate,
      label: '开空调'),
  ControlActionSpec(
      id: 'climate_off',
      category: ControlActionCategory.climate,
      label: '关空调'),
  ControlActionSpec(
      id: 'climate_temperature',
      category: ControlActionCategory.climate,
      label: '设置温度'),
  ControlActionSpec(
      id: 'ac_on',
      category: ControlActionCategory.climate,
      label: '开制冷'),
  ControlActionSpec(
      id: 'ac_off',
      category: ControlActionCategory.climate,
      label: '关制冷'),
  ControlActionSpec(
      id: 'fast_heat',
      category: ControlActionCategory.climate,
      label: '快速升温'),
  ControlActionSpec(
      id: 'fast_cool',
      category: ControlActionCategory.climate,
      label: '快速降温'),
  ControlActionSpec(
      id: 'combined_climate_control',
      category: ControlActionCategory.climate,
      label: '综合空调'),
  ControlActionSpec(
      id: 'remote_climate_control',
      category: ControlActionCategory.climate,
      label: '远程空调'),
  // 引擎
  ControlActionSpec(
      id: 'engine_start',
      category: ControlActionCategory.engine,
      label: '启动引擎',
      needsConfirmation: true),
  ControlActionSpec(
      id: 'engine_stop',
      category: ControlActionCategory.engine,
      label: '关闭引擎',
      needsConfirmation: true),
  // 灯光/鸣笛/寻车
  ControlActionSpec(
      id: 'flash',
      category: ControlActionCategory.lightSign,
      label: '闪灯'),
  ControlActionSpec(
      id: 'honk',
      category: ControlActionCategory.lightSign,
      label: '鸣笛'),
  ControlActionSpec(
      id: 'horn',
      category: ControlActionCategory.lightSign,
      label: '喇叭'),
  ControlActionSpec(
      id: 'honk_flash',
      category: ControlActionCategory.lightSign,
      label: '鸣笛闪灯'),
  ControlActionSpec(
      id: 'find',
      category: ControlActionCategory.lightSign,
      label: '寻车'),
  ControlActionSpec(
      id: 'find_flash',
      category: ControlActionCategory.lightSign,
      label: '寻车闪灯'),
  // 座椅/方向盘（锦绣是否配备需真机确认）
  ControlActionSpec(
      id: 'seat_heat_on',
      category: ControlActionCategory.seat,
      label: '座椅加热开'),
  ControlActionSpec(
      id: 'seat_heat_off',
      category: ControlActionCategory.seat,
      label: '座椅加热关'),
  ControlActionSpec(
      id: 'seat_vent_on',
      category: ControlActionCategory.seat,
      label: '座椅通风开'),
  ControlActionSpec(
      id: 'seat_vent_off',
      category: ControlActionCategory.seat,
      label: '座椅通风关'),
  ControlActionSpec(
      id: 'seat_heating_level',
      category: ControlActionCategory.seat,
      label: '座椅加热档位'),
  ControlActionSpec(
      id: 'seat_ventilation_level',
      category: ControlActionCategory.seat,
      label: '座椅通风档位'),
  ControlActionSpec(
      id: 'steering_heat_on',
      category: ControlActionCategory.seat,
      label: '方向盘加热开'),
  ControlActionSpec(
      id: 'steering_heat_off',
      category: ControlActionCategory.seat,
      label: '方向盘加热关'),
  ControlActionSpec(
      id: 'remote_seat_preheat_switch',
      category: ControlActionCategory.seat,
      label: '远程座椅预热'),
  // 充电（新能源专有，博越 L 不适用）
  ControlActionSpec(
      id: 'charge_start',
      category: ControlActionCategory.charge,
      label: '开始充电',
      needsConfirmation: true),
  ControlActionSpec(
      id: 'charge_stop',
      category: ControlActionCategory.charge,
      label: '停止充电',
      needsConfirmation: true),
  ControlActionSpec(
      id: 'battery_preheat_on',
      category: ControlActionCategory.charge,
      label: '电池预热开'),
  ControlActionSpec(
      id: 'battery_preheat_off',
      category: ControlActionCategory.charge,
      label: '电池预热关'),
  ControlActionSpec(
      id: 'charge_port_open',
      category: ControlActionCategory.charge,
      label: '开充电口'),
  ControlActionSpec(
      id: 'charge_port_close',
      category: ControlActionCategory.charge,
      label: '关充电口'),
  // 外放电（新能源专有）
  ControlActionSpec(
      id: 'discharge_start',
      category: ControlActionCategory.discharge,
      label: '开启外放电',
      needsConfirmation: true),
  ControlActionSpec(
      id: 'discharge_stop',
      category: ControlActionCategory.discharge,
      label: '停止外放电',
      needsConfirmation: true),
  ControlActionSpec(
      id: 'discharge_soc',
      category: ControlActionCategory.discharge,
      label: '外放电限值'),
  // 滑门（MPV 专有）
  ControlActionSpec(
      id: 'left_sliding_stop',
      category: ControlActionCategory.sliding,
      label: '左滑门停'),
  ControlActionSpec(
      id: 'right_sliding_stop',
      category: ControlActionCategory.sliding,
      label: '右滑门停'),
  ControlActionSpec(
      id: 'all_sliding_stop',
      category: ControlActionCategory.sliding,
      label: '全部滑门停'),
  // 引擎盖
  ControlActionSpec(
      id: 'hood_unlock',
      category: ControlActionCategory.hood,
      label: '引擎盖解锁'),
  ControlActionSpec(
      id: 'hood_lock',
      category: ControlActionCategory.hood,
      label: '引擎盖上锁'),
];

/// 全部 action（离线还原，未按车型过滤）。
List<ControlActionSpec> get allControlActions => List.unmodifiable(_specs);


/// 精确查找 action 描述；不存在返回 null。
ControlActionSpec? findControlAction(String id) {
  for (final spec in _specs) {
    if (spec.id == id) return spec;
  }
  return null;
}

/// 旧 App 在发送前使用的 action 别名规范化（2.0.87 已验证别名两端均存在）。
/// 仅做字符串归一，不判断目标车是否支持。
String canonicalizeAction(String action) {
  return switch (action.trim()) {
    'light_show_on' => 'light_show_open',
    'light_show_off' => 'light_show_close',
    'window_down' => 'window_open',
    'window_up' => 'window_close',
    'vent' || 'ventilation' || 'ventilate' => 'window_vent',
    'approach_unlock_open' => 'approach_unlock',
    'approach_unlock_close' => 'approach_unlock',
    'walk_away_lock_open' ||
    'walk_away_lock_close' ||
    'walkaway_lock' ||
    'walkaway_lock_close' =>
      'walk_away_lock',
    'honk' => 'horn',
    final value => value,
  };
}
