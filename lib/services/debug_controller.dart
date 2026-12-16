/// 诊断会话控制器：持有日志、请求客户端和真实网络开关。
///
/// 车控永远只有请求计划，不提供发送入口。真实网络开关只影响登录/只读请求。
library;

import 'package:flutter/foundation.dart';

import 'cloud_envelope.dart' show GeelyDartProofProvider;
import 'envelope_probe.dart' show EnvelopeProbe, ProbeResult;
import 'geely_protocol.dart';
import 'http_transport.dart';
import 'protocol_trace.dart';
import 'recovered_signer.dart';

class DebugController extends ChangeNotifier {
  DebugController()
      : trace = ProtocolTrace(),
        _signer = RecoveredRequestSigner(
          proofProvider: const GeelyDartProofProvider(),
        ) {
    _client = GeelyCloudClient(
      signer: _signer,
      transport: TracingTransport(
        inner: HttpGeelyTransport(),
        trace: trace,
      ),
    );
    _rebuildProbe();
  }

  final ProtocolTrace trace;
  final RecoveredRequestSigner _signer;
  late final GeelyCloudClient _client;

  bool _realNetwork = false;
  String _profileLabel = 'UC CA';
  String? _lastError;
  String _deviceSn = 'heihei-debug-device';
  ProbeResult? _lastProbe;

  bool get realNetwork => _realNetwork;
  String get profileLabel => _profileLabel;
  String? get lastError => _lastError;
  GeelyCloudClient get client => _client;
  RecoveredProfile get currentProfile => _profile;
  String get deviceSn => _deviceSn;
  ProbeResult? get lastProbe => _lastProbe;
  bool get hasSession => _probe.hasSession;

  /// CloudEnvelope 探针。开关关闭时 transport 为 null，绝不发请求。
  late EnvelopeProbe _probe;
  EnvelopeProbe get probe => _probe;

  void _rebuildProbe() {
    _probe = EnvelopeProbe(
      trace: trace,
      proofProvider: const GeelyDartProofProvider(),
      transport: _realNetwork ? HttpEnvelopeTransport() : null,
      deviceSn: _deviceSn,
      appVersionCode: '2.0.71',
    );
  }

  void setRealNetwork(bool value) {
    _realNetwork = value;
    _rebuildProbe();
    notifyListeners();
  }

  void setDeviceSn(String value) {
    if (value.trim().isEmpty) return;
    _deviceSn = value.trim();
    _rebuildProbe();
    notifyListeners();
  }

  /// 运行 CloudEnvelope 握手，并把明文写入日志。受真实网络开关控制。
  Future<void> runHandshake({String? accessCode}) async {
    if (!_realNetwork) {
      _lastError = '请先打开“真实网络”开关';
      notifyListeners();
      return;
    }
    _rebuildProbe();
    _lastProbe = await _probe.runHandshake(accessCode: accessCode);
    _lastError = _lastProbe!.ok ? null : _lastProbe!.error;
    notifyListeners();
  }

  /// 对只读端点发送加密请求并解密。车控路径始终被拦截。
  Future<void> sendEncrypted(String path, Map<String, Object?> body) async {
    if (!_realNetwork) {
      _lastError = '请先打开“真实网络”开关';
      notifyListeners();
      return;
    }
    _lastProbe = await _probe.sendEncrypted(path: path, jsonBody: body);
    _lastError = _lastProbe!.ok ? null : _lastProbe!.error;
    notifyListeners();
  }

  void setProfile(RecoveredProfile profile) {
    final rebuilt = RecoveredRequestSigner(
      profile: profile,
      proofProvider: const GeelyDartProofProvider(),
    );
    _profile = profile;
    _profileLabel = switch (profile) {
      RecoveredProfile.ucCa => 'UC CA',
      RecoveredProfile.tocCa => 'TOC CA',
      RecoveredProfile.sncTsp => 'SNC TSP',
    };
    _client = GeelyCloudClient(
      signer: rebuilt,
      transport: TracingTransport(
        inner: HttpGeelyTransport(),
        trace: trace,
      ),
    );
    notifyListeners();
  }

  RecoveredProfile _profile = RecoveredProfile.ucCa;

  /// 生成请求计划并写入日志，不发送。用于检查恢复的字段结构。
  void previewPlan(GeelyRequestPlan plan, {String label = '请求计划'}) {
    trace.addPlan(label: label, plan: plan);
    _lastError = null;
    notifyListeners();
  }

  /// 生成带真实签名头的请求并写入日志，不发送。
  Future<void> previewSigned(GeelyRequestPlan plan,
      {String label = '已签名请求'}) async {
    try {
      final signer = _client.signer;
      if (signer == null) throw const GeelyProtocolException('签名器未配置');
      final headers = await signer.sign(plan);
      trace.addPlan(
        label: label,
        plan: plan,
        signedHeaders: headers,
        note: '签名已生成，未发送',
      );
      _lastError = null;
    } catch (error) {
      _lastError = error.toString();
      trace.addError(label: label, error: error);
    }
    notifyListeners();
  }

  /// 通过真实网络发送非车控请求。仅在开关打开时允许。
  Future<void> sendReadOnly(
    GeelyRequestPlan plan, {
    String label = '真实请求',
  }) async {
    if (HttpGeelyTransport.blockedPaths.contains(plan.uri.path)) {
      _lastError = '车控指令禁止从诊断页发送';
      notifyListeners();
      return;
    }
    if (!_realNetwork) {
      _lastError = '请先打开“真实网络”开关';
      notifyListeners();
      return;
    }
    try {
      final signer = _client.signer;
      final transport = _client.transport;
      if (signer == null || transport == null) {
        throw const GeelyProtocolException('签名器或传输层未配置');
      }
      final headers = await signer.sign(plan);
      await transport.send(plan, headers);
      _lastError = null;
    } catch (error) {
      _lastError = error.toString();
    }
    notifyListeners();
  }

  void clear() {
    trace.clear();
    _lastError = null;
    notifyListeners();
  }
}
