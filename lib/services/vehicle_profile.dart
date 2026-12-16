/// 车型专属能力档案。
///
/// 2.0.87 是「全车型通吃」的通用配置型客户端，内置 127 个 action，覆盖燃油、
/// 新能源、MPV 等不同平台。本项目只服务一台车：2025 款博越 L 锦绣（1.5TD 汽油）。
/// 因此这里定义唯一事实来源——白名单里列出的能力才会在 App 中暴露，其余一律
/// 视为「本车型不支持或不适配」，即使协议字典里存在也不展示、不下发。
///
/// 注意：白名单基于公开配置与实车确认，仍需用只读能力在真机上做最终探测。
/// 本模块只做能力描述，不发送任何请求。
library;

import 'control_actions.dart';

/// 动力类型，用于解释为何排除某些能力。
enum Powertrain {
  gasoline('汽油'),
  hybrid('油电混动'),
  plugInHybrid('插电混动'),
  batteryElectric('纯电');

  const Powertrain(this.label);
  final String label;
}

/// 一项被主动排除的能力及原因。
class ExcludedCapability {
  final String category;
  final String reason;

  const ExcludedCapability(this.category, this.reason);

  Map<String, Object?> toJson() => {'category': category, 'reason': reason};
}

/// 一台车的完整能力画像。
class VehicleProfile {
  final String id;
  final String modelName;
  final int modelYear;
  final String trim;
  final Powertrain powertrain;

  /// 该车型支持的 action id 白名单（已规范化）。
  final Set<String> supportedActionIds;

  /// 主动排除项，供诊断页与文档解释「为什么没有」。
  final List<ExcludedCapability> excludedCapabilities;

  const VehicleProfile({
    required this.id,
    required this.modelName,
    required this.modelYear,
    required this.trim,
    required this.powertrain,
    required this.supportedActionIds,
    required this.excludedCapabilities,
  });

  String get displayName => '$modelYear 款 $modelName $trim';

  /// action 是否属于本车型支持范围。先做别名规范化再判定。
  bool supports(String actionId) =>
      supportedActionIds.contains(canonicalizeAction(actionId));

  /// 本车型支持的能力，按类别与名称有序返回。
  List<ControlActionSpec> get supportedActions {
    final specs = allControlActions
        .where((s) => supportedActionIds.contains(s.id))
        .toList();
    specs.sort((a, b) {
      final byCategory = a.category.index.compareTo(b.category.index);
      return byCategory != 0 ? byCategory : a.label.compareTo(b.label);
    });
    return List.unmodifiable(specs);
  }

  /// 按类别分组，供 UI 直接渲染。
  Map<ControlActionCategory, List<ControlActionSpec>> get groupedActions {
    final result = <ControlActionCategory, List<ControlActionSpec>>{};
    for (final spec in supportedActions) {
      result.putIfAbsent(spec.category, () => <ControlActionSpec>[]).add(spec);
    }
    return result;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'displayName': displayName,
        'powertrain': powertrain.name,
        'supportedActionIds': supportedActionIds.toList()..sort(),
        'excludedCapabilities':
            excludedCapabilities.map((e) => e.toJson()).toList(),
      };
}

/// 2025 博越 L 锦绣版的白名单。
///
/// 分组与实际操作一一对应：门锁 / 离车闭锁靠近解锁 / 电动尾门 / 车窗 /
/// 空调 / 远程启动 / 灯光鸣笛寻车 / 座椅加热与通风。
const Set<String> _jinxiuActionIds = <String>{
  // 门锁与无钥匙进出
  'lock',
  'unlock',
  'walk_away_lock',
  'approach_unlock',
  // 电动尾门（标配，含位置记忆）
  'trunk_open',
  'trunk_close',
  'remote_trunk_open',
  // 车窗（全车一键升降）
  'window_open',
  'window_close',
  'window_vent',
  'remote_window_open',
  'remote_window_close',
  'remote_window_ventilate',
  // 空调（自动双区）
  'climate_on',
  'climate_off',
  'climate_temperature',
  'ac_on',
  'ac_off',
  'fast_heat',
  'fast_cool',
  'remote_climate_control',
  // 远程启动
  'engine_start',
  'engine_stop',
  // 灯光 / 鸣笛 / 寻车
  'horn',
  'honk_flash',
  'find',
  'find_flash',
  // 座椅（实车确认：加热 + 通风均有）
  'seat_heat_on',
  'seat_heat_off',
  'seat_heating_level',
  'seat_vent_on',
  'seat_vent_off',
  'seat_ventilation_level',
};

/// 主动排除项：协议字典里有，但不适配这台车或用户不需要。
const List<ExcludedCapability> _jinxiuExcluded = <ExcludedCapability>[
  ExcludedCapability('充电', '锦绣为 1.5T 汽油车，无充电口与电池管理'),
  ExcludedCapability('外放电', '汽油车不支持 V2L 外放电'),
  ExcludedCapability('电池预热', '无动力电池，不适用'),
  ExcludedCapability('滑门', '5 门 5 座 SUV，无侧滑门'),
  ExcludedCapability('前备箱', '汽油车无前备箱'),
  ExcludedCapability('引擎盖电动开合', '锦绣未配备电动引擎盖'),
  ExcludedCapability('方向盘加热', '实车未确认配备，用户不需要'),
  ExcludedCapability('隐私闭锁', '用户未确认支持，保守剔除'),
  ExcludedCapability('座椅远程预热', '与座椅加热重叠，且用户未要求'),
];

/// 本项目唯一目标车型的档案。
const VehicleProfile boyueLJinxiu2025 = VehicleProfile(
  id: 'geely_boyue_l_2025_jinxiu_15t',
  modelName: '博越 L',
  modelYear: 2025,
  trim: '锦绣版',
  powertrain: Powertrain.gasoline,
  supportedActionIds: _jinxiuActionIds,
  excludedCapabilities: _jinxiuExcluded,
);
