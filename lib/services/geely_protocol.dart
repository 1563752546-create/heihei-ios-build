/// 吉利云协议骨架。
///
/// 这些路径来自旧 IPA 的静态字符串提取，尚未经过真实请求验证。
/// 签名器和传输层由调用方注入，避免把未验证的协议固化进 UI。
library;

import 'control_actions.dart' show canonicalizeAction;

class GeelyProtocolException implements Exception {
  final String message;
  const GeelyProtocolException(this.message);

  @override
  String toString() => 'GeelyProtocolException: $message';
}

class GeelySession {
  final String accessToken;
  final String? refreshToken;
  final String? userId;
  final String? currentVin;
  final String? phoneOrAccount;
  final List<Map<String, Object?>> vehicles;
  final DateTime? expiresAt;

  const GeelySession({
    required this.accessToken,
    this.refreshToken,
    this.userId,
    this.currentVin,
    this.phoneOrAccount,
    this.vehicles = const [],
    this.expiresAt,
  });

  bool get isExpired {
    final until = expiresAt;
    return until != null && !until.isAfter(DateTime.now());
  }

  /// 不把令牌写入日志或错误信息。
  @override
  String toString() =>
      'GeelySession(userId: $userId, hasToken: true, expired: $isExpired)';
}

class GeelyEndpoints {
  final String baseUrl;

  // 认证
  final String loginPath;
  final String sendSmsPath;
  final String loginV1Path;
  final String logoutPath;
  final String refreshTokenPath;
  final String captchaConfigPath;
  final String captchaValidatePath;
  final String smsRiskSendPath;
  final String smsRiskValidatePath;

  // 车辆与车况
  final String vehiclesPath;
  final String livePath;
  final String vehiclesSwitchPath;

  // 车控
  final String controlPath;
  final String controlLogsPath;
  final String extendedActionPath;

  // 数字钥匙 / 蓝牙协议
  final String dkProtocolPath;
  final String dkProtocolBlobPath;
  final String dkListPath;
  final String dkCreateOwnerPath;
  final String dkProvisionPath;
  final String dkSharePath;
  final String dkSwitchPath;

  // 扩展（新能源/围栏/共享/哨兵）
  final String evInfoPath;
  final String evBookingPath;
  final String fenceListPath;
  final String sentinelPath;

  // 应用服务
  final String handshakePath;
  final String noticesPath;
  final String clientStatusPath;
  final String logsReportPath;
  final String versionCheckPath;

  const GeelyEndpoints({
    this.baseUrl = 'https://106.54.41.146/geely-cloud',
    this.loginPath = '/v1/auth/login/sms',
    this.sendSmsPath = '/v1/auth/sms/send',
    this.loginV1Path = '/v1/auth/login/v1',
    this.logoutPath = '/v1/auth/logout',
    this.refreshTokenPath = '/api/v1/user/refresh?refreshToken=',
    this.captchaConfigPath = '/v1/auth/captcha/config',
    this.captchaValidatePath = '/v1/auth/captcha/validate',
    this.smsRiskSendPath = '/v1/auth/sms/risk_send',
    this.smsRiskValidatePath = '/v1/auth/sms/risk_validate',
    this.vehiclesPath = '/v1/vehicles/list',
    this.livePath = '/v1/vehicles/live',
    this.vehiclesSwitchPath = '/v1/vehicles/switch',
    this.controlPath = '/v1/control/send',
    this.controlLogsPath = '/v1/control/logs',
    this.extendedActionPath = '/v1/extended/action',
    this.dkProtocolPath = '/v1/dk/protocol',
    this.dkProtocolBlobPath = '/v1/dk/protocol/blob',
    this.dkListPath = '/v1/dk/list',
    this.dkCreateOwnerPath = '/v1/dk/create_owner',
    this.dkProvisionPath = '/v1/dk/provision',
    this.dkSharePath = '/v1/dk/share',
    this.dkSwitchPath = '/v1/dk/switch',
    this.evInfoPath = '/v1/extended/ev/info',
    this.evBookingPath = '/v1/extended/ev/booking',
    this.fenceListPath = '/v1/extended/fence/list',
    this.sentinelPath = '/v1/extended/sentinel',
    this.handshakePath = '/v1/sec/handshake',
    this.noticesPath = '/v1/app/notices',
    this.clientStatusPath = '/v1/app/client_status',
    this.logsReportPath = '/v1/app/logs/report',
    this.versionCheckPath = '/v1/app/version/check',
  });

  Uri resolve(String path) => Uri.parse('$baseUrl$path');

  /// 2.0.87 静态恢复出的全部路径，供诊断与比对使用。
  static const List<String> recoveredPaths = [
    '/v1/auth/login/sms',
    '/v1/auth/login/password',
    '/v1/auth/login/v1',
    '/v1/auth/logout',
    '/v1/auth/sms/send',
    '/v1/auth/sms/risk_send',
    '/v1/auth/sms/risk_validate',
    '/v1/auth/captcha/config',
    '/v1/auth/captcha/validate',
    '/v1/auth/local_bundle',
    '/v1/sec/handshake',
    '/v1/vehicles/list',
    '/v1/vehicles/live',
    '/v1/vehicles/switch',
    '/v1/control/send',
    '/v1/control/logs',
    '/v1/extended/action',
    '/v1/extended/ev/info',
    '/v1/extended/ev/booking',
    '/v1/extended/ev/travel',
    '/v1/extended/fence/list',
    '/v1/extended/fence/save',
    '/v1/extended/fence/toggle',
    '/v1/extended/sentinel',
    '/v1/extended/share/list',
    '/v1/extended/share/mutate',
    '/v1/dk/protocol',
    '/v1/dk/protocol/blob',
    '/v1/dk/list',
    '/v1/dk/create_owner',
    '/v1/dk/provision',
    '/v1/dk/share',
    '/v1/dk/switch',
    '/v1/dk/phonecoef',
    '/v1/dk/repush',
    '/v1/dk/delete',
    '/v1/app/notices',
    '/v1/app/client_status',
    '/v1/app/logs/report',
    '/v1/app/version/check',
    '/v1/run/log/list',
    '/v1/run/log/point',
    '/api/v1/user/refresh',
  ];
}

/// 待签名请求。登录和只读车况字段已从旧 App 机器码恢复；
/// 加密信封、响应字段和真实签名参数仍需联调验证。
class GeelyRequestPlan {
  final String method;
  final Uri uri;
  final Map<String, Object?> body;
  final Map<String, String> unsignedHeaders;

  const GeelyRequestPlan({
    required this.method,
    required this.uri,
    required this.body,
    this.unsignedHeaders = const {},
  });

  /// 返回可检查的结构，不包含令牌。
  Map<String, Object?> toJson() => {
        'method': method,
        'url': uri.toString(),
        'body': body,
        'unsignedHeaders': unsignedHeaders,
      };
}

class GeelyResponse {
  final int statusCode;
  final Map<String, Object?> json;
  const GeelyResponse(this.statusCode, this.json);
}

enum GeelyControlStatus { success, pending, failed, unknown }

/// 车控响应只表示云端受理状态；`pending` 不能当作车辆已完成动作。
class GeelyControlResult {
  final GeelyControlStatus status;
  final String? code;
  final String? action;
  final String? message;

  const GeelyControlResult({
    required this.status,
    this.code,
    this.action,
    this.message,
  });

  bool get isSuccess => status == GeelyControlStatus.success;
  bool get isPending => status == GeelyControlStatus.pending;

  factory GeelyControlResult.fromJson(Map<String, Object?> json) {
    final rawStatus = json['status'];
    final status = switch (rawStatus) {
      'success' => GeelyControlStatus.success,
      'pending' => GeelyControlStatus.pending,
      'failed' || 'failure' || 'error' => GeelyControlStatus.failed,
      _ => GeelyControlStatus.unknown,
    };
    return GeelyControlResult(
      status: status,
      code: _stringOrNull(json['code']),
      action: _stringOrNull(json['action']),
      message: _stringOrNull(json['message']),
    );
  }
}

String? _stringOrNull(Object? value) {
  if (value is String && value.isNotEmpty) return value;
  if (value is num) return value.toString();
  return null;
}

/// 旧 App 在发送前使用的 action 别名规范化。
///
/// 实现委托给 [canonicalizeAction]，其别名两端已在 2.0.87 的 AOT 字符串中
/// 逐项验证存在。
String canonicalGeelyControlAction(String action) => canonicalizeAction(action);

abstract interface class GeelyRequestSigner {
  /// 必须返回完整签名头。不要在此方法中记录 body 或令牌。
  Future<Map<String, String>> sign(GeelyRequestPlan request);
}

abstract interface class GeelyTransport {
  Future<GeelyResponse> send(
    GeelyRequestPlan request,
    Map<String, String> headers,
  );
}

class GeelyCloudClient {
  final GeelyEndpoints endpoints;
  final GeelyRequestSigner? signer;
  final GeelyTransport? transport;
  GeelySession? _session;

  GeelyCloudClient({
    this.endpoints = const GeelyEndpoints(),
    this.signer,
    this.transport,
  });

  GeelySession? get session => _session;
  bool get isAuthenticated => _session != null && !_session!.isExpired;
  bool get canSendRequests => signer != null && transport != null;

  void restoreSession(GeelySession session) {
    if (session.accessToken.isEmpty) {
      throw const GeelyProtocolException('访问令牌不能为空');
    }
    _session = session;
  }

  void clearSession() => _session = null;

  GeelyRequestPlan planSmsLogin({
    required String phone,
    required String smsCode,
    required Map<String, Object?> device,
    String txCookie = '',
    String? riskCertifyId,
  }) {
    _validateChinaPhone(phone);
    if (!RegExp(r'^\d{4,8}$').hasMatch(smsCode)) {
      throw const GeelyProtocolException('验证码格式不正确');
    }
    if (device.isEmpty) {
      throw const GeelyProtocolException('设备信息不能为空');
    }
    return GeelyRequestPlan(
      method: 'POST',
      uri: endpoints.resolve(endpoints.loginPath),
      body: {
        'phone': phone,
        'code': smsCode,
        'txCookie': txCookie,
        if (riskCertifyId != null && riskCertifyId.isNotEmpty)
          'riskCertifyId': riskCertifyId,
        'device': device,
      },
    );
  }

  GeelyRequestPlan planSendSmsCode({
    required String phone,
    required String certifyId,
    Map<String, Object?> device = const {},
  }) {
    _validateChinaPhone(phone);
    return GeelyRequestPlan(
      method: 'POST',
      uri: endpoints.resolve(endpoints.sendSmsPath),
      body: {
        'mobile': phone,
        'certifyId': certifyId,
        if (device.isNotEmpty) 'device': device,
      },
    );
  }

  GeelyRequestPlan planV1Login({
    required String username,
    required String password,
    Map<String, Object?> device = const {},
  }) =>
      GeelyRequestPlan(
        method: 'POST',
        uri: endpoints.resolve(endpoints.loginV1Path),
        body: {
          'username': username,
          'password': password,
          if (device.isNotEmpty) 'device': device,
        },
      );

  GeelyRequestPlan planVehicles() => GeelyRequestPlan(
        method: 'POST',
        uri: endpoints.resolve(endpoints.vehiclesPath),
        body: const {},
      );

  GeelyRequestPlan planLiveState({required String vin}) {
    if (vin.trim().isEmpty) {
      throw const GeelyProtocolException('车辆 VIN 不能为空');
    }
    return GeelyRequestPlan(
      method: 'POST',
      uri: endpoints.resolve(endpoints.livePath),
      body: {'vin': vin},
    );
  }

  /// 只生成车控请求计划，不提供发送方法。
  ///
  /// action 别名和 `success/pending` 状态已从旧 IPA 恢复，但最终车辆状态
  /// 确认仍未联调；在完成真实验证前，不得把此计划直接交给传输层。
  GeelyRequestPlan planControlSend({
    String? vin,
    required String action,
    Map<String, Object?> extra = const {},
  }) {
    final canonicalAction = canonicalGeelyControlAction(action);
    if (canonicalAction.isEmpty) {
      throw const GeelyProtocolException('车控 action 不能为空');
    }
    return GeelyRequestPlan(
      method: 'POST',
      uri: endpoints.resolve(endpoints.controlPath),
      body: {
        if (vin != null && vin.trim().isNotEmpty) 'vin': vin.trim(),
        'action': canonicalAction,
        if (extra.isNotEmpty) 'extra': extra,
      },
    );
  }

  Future<GeelySession> loginWithSmsCode({
    required String phone,
    required String smsCode,
    required Map<String, Object?> device,
    String txCookie = '',
    String? riskCertifyId,
  }) async {
    final response = await _send(planSmsLogin(
      phone: phone,
      smsCode: smsCode,
      device: device,
      txCookie: txCookie,
      riskCertifyId: riskCertifyId,
    ));
    final data = _loginDataMap(response);
    final token = _firstString(
        data, const ['cloudToken', 'accessToken', 'uspToken', 'v1Token']);
    if (token == null || token.isEmpty) {
      throw const GeelyProtocolException('登录响应中未找到访问令牌，需确认真实响应结构');
    }
    final session = GeelySession(
      accessToken: token,
      refreshToken: _firstString(data, const ['refreshToken']),
      userId: _firstString(
          data, const ['accountId', 'userId', 'uid', 'gl_user_id']),
      currentVin: _firstString(data, const ['currentVin', 'vin']),
      phoneOrAccount: _firstString(data, const ['phoneOrAccount']),
      vehicles: _mapList(data['vehicles']),
    );
    restoreSession(session);
    return session;
  }

  Future<Map<String, Object?>> fetchVehicles() async {
    final response = await _send(planVehicles(), authenticated: true);
    return _dataMap(response);
  }

  Future<Map<String, Object?>> fetchLiveState(String vin) async {
    final response = await _send(planLiveState(vin: vin), authenticated: true);
    return _dataMap(response);
  }

  Future<GeelyResponse> _send(
    GeelyRequestPlan plan, {
    bool authenticated = false,
  }) async {
    final requestSigner = signer;
    final requestTransport = transport;
    if (requestSigner == null || requestTransport == null) {
      throw const GeelyProtocolException('签名器或传输层尚未配置，未发送任何请求');
    }
    if (authenticated) {
      final current = _session;
      if (current == null || current.isExpired) {
        throw const GeelyProtocolException('登录状态无效或已过期');
      }
    }
    final headers = await requestSigner.sign(plan);
    final response = await requestTransport.send(plan, headers);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw GeelyProtocolException('服务器返回 HTTP ${response.statusCode}');
    }
    return response;
  }

  Map<String, Object?> _loginDataMap(GeelyResponse response) {
    // AppState._applyCloudLoginResponse 直接读取根字段；同时兼容 data 包装。
    const directKeys = [
      'cloudToken',
      'accessToken',
      'uspToken',
      'v1Token',
      'currentVin',
      'accountId',
      'phoneOrAccount',
      'vehicles',
    ];
    if (directKeys.any(response.json.containsKey)) return response.json;
    return _dataMap(response);
  }

  Map<String, Object?> _dataMap(GeelyResponse response) {
    final data = response.json['data'];
    if (data is Map<String, Object?>) return data;
    if (data is Map) return Map<String, Object?>.from(data);
    throw const GeelyProtocolException('响应缺少 data 对象，需确认真实响应结构');
  }

  List<Map<String, Object?>> _mapList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, Object?>.from(item))
        .toList(growable: false);
  }

  String? _firstString(Map<String, Object?> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }

  static void _validateChinaPhone(String phone) {
    if (!RegExp(r'^1\d{10}$').hasMatch(phone)) {
      throw const GeelyProtocolException('请输入 11 位中国大陆手机号');
    }
  }
}
