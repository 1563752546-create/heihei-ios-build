/// 控制通道选择与回执语义，来自 MOLO 2.0.87 的产品逻辑还原。
///
/// 2.0.87 的中文说明明确写出：手机钥匙显示「已连接」时，车控优先走蓝牙近场
/// 直连（BleDkExtendedChannel），否则降级到云端。云端返回 `success` 只代表
/// 「已提交，等待车辆回执」，不是车辆已执行完成；回执车辆不符要拒绝。
///
/// 本模块只做决策与状态解释，不含任何蓝牙/网络发送，也不会自动发指令。
library;

/// 指令下发通道。
enum ControlChannel {
  /// 蓝牙近场直连（手机钥匙已连接）。
  ble,

  /// 云端转发。
  cloud,
}

/// 通道决策结果。
class ControlChannelDecision {
  final ControlChannel channel;
  final String reason;

  const ControlChannelDecision(this.channel, this.reason);

  bool get isBle => channel == ControlChannel.ble;
  bool get isCloud => channel == ControlChannel.cloud;

  Map<String, Object?> toJson() => {
        'channel': channel.name,
        'reason': reason,
      };

  /// 依据蓝牙钥匙连接状态选择通道。
  ///
  /// [bleKeyConnected] 为 true 时走近场 BLE，否则走云端。这与 2.0.87 的
  /// 「手机钥匙显示已连接时优先蓝牙，无需消耗流量」说明一致。
  factory ControlChannelDecision.forRequest({
    required bool bleKeyConnected,
    bool preferBle = true,
  }) {
    if (preferBle && bleKeyConnected) {
      return const ControlChannelDecision(
        ControlChannel.ble,
        '手机蓝牙钥匙已连接，优先近场直连',
      );
    }
    return const ControlChannelDecision(
      ControlChannel.cloud,
      '蓝牙钥匙未连接或未启用近场，降级云端转发',
    );
  }
}

/// 车控回执状态。
///
/// 与云端 HTTP `success` 区分：`submitted` 只是云端受理，车辆可能尚未执行。
enum ControlReceiptStatus {
  /// 云端已受理，等待车辆回执。
  submitted,

  /// 已收到车辆成功回执。
  confirmed,

  /// 明确失败。
  failed,

  /// 回执与当前车辆不符，必须拒绝采信。
  vehicleMismatch,

  /// 超时未收到回执。
  timeout,
}

/// 一次车控的最终解释结果。
class ControlReceipt {
  final ControlReceiptStatus status;
  final String? message;

  const ControlReceipt(this.status, {this.message});

  /// 是否已确认车辆真正执行完成。
  bool get isConfirmed => status == ControlReceiptStatus.confirmed;

  /// 是否仍需要等待回执（不能当作已完成）。
  bool get isAwaiting => status == ControlReceiptStatus.submitted;

  /// 是否应视为失败或不可采信。
  bool get isRejected => switch (status) {
        ControlReceiptStatus.failed ||
        ControlReceiptStatus.vehicleMismatch ||
        ControlReceiptStatus.timeout =>
          true,
        _ => false,
      };

  Map<String, Object?> toJson() => {
        'status': status.name,
        'message': message,
      };

  /// 把云端响应和车辆回执组合成最终状态。
  ///
  /// [cloudStatus] 为云端返回的 `status`（success/pending/failed）。
  /// [receiptVin] 为回执携带的 VIN；[expectedVin] 为当前选中车辆 VIN。
  /// [vehicleReceiptOk] 表示是否收到车辆成功回执。
  /// [timedOut] 表示等待回执是否超时。
  factory ControlReceipt.resolve({
    required String cloudStatus,
    String? receiptVin,
    String? expectedVin,
    bool vehicleReceiptOk = false,
    bool timedOut = false,
  }) {
    final normalized = cloudStatus.trim().toLowerCase();
    if (normalized == 'failed' || normalized == 'error') {
      return const ControlReceipt(
        ControlReceiptStatus.failed,
        message: '云端返回失败',
      );
    }
    // 回执 VIN 与当前车辆不符：即使 success 也拒绝采信。
    if (receiptVin != null &&
        receiptVin.trim().isNotEmpty &&
        expectedVin != null &&
        expectedVin.trim().isNotEmpty &&
        receiptVin.trim() != expectedVin.trim()) {
      return const ControlReceipt(
        ControlReceiptStatus.vehicleMismatch,
        message: '回执与当前车辆不符，请核实车况',
      );
    }
    if (vehicleReceiptOk) {
      return const ControlReceipt(
        ControlReceiptStatus.confirmed,
        message: '已收到车辆成功回执',
      );
    }
    if (timedOut) {
      return const ControlReceipt(
        ControlReceiptStatus.timeout,
        message: '未收到成功回执，请核实车况',
      );
    }
    // success/pending 都只是「已提交，等待车辆回执」。
    return const ControlReceipt(
      ControlReceiptStatus.submitted,
      message: '已提交，等待车辆回执',
    );
  }
}
