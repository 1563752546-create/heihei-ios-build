/// CloudEnvelope 内置协议探针。
///
/// 把「握手 → 派生会话密钥 → 加密请求 → 解密响应」串成一条可执行链路，
/// 并把**加密前的明文请求**和**解密后的明文响应**写入 [ProtocolTrace]，
/// 用于真机验证从 2.0.71/2.0.87 AOT 恢复的协议是否与服务器一致。
///
/// 安全边界：
/// 1. 车控路径 `/v1/control/*` 在本探针中始终被拒绝，无任何发送入口；
/// 2. 网络传输通过注入的 [EnvelopeTransport] 提供，默认不注入就不会发请求；
/// 3. 明文仅写入本地内存日志，导出时由 [TraceRedactor] 脱敏令牌/手机号等字段。
library;

import 'dart:convert';

import 'package:pointycastle/export.dart' show ECPrivateKey;

import 'cloud_envelope.dart';
import 'geely_protocol.dart'
    show GeelyEndpoints, GeelyProtocolException;
import 'protocol_trace.dart' show ProtocolTrace;

/// 原始加密传输接口。返回 HTTP 状态、响应头与原始响应字节。
///
/// 由调用方注入：真机用 dart:io 的 HTTP 实现，测试用内存假实现。
abstract interface class EnvelopeTransport {
  Future<EnvelopeHttpResponse> send({
    required Uri uri,
    required String method,
    required Map<String, String> headers,
    required String body,
  });
}

class EnvelopeHttpResponse {
  final int statusCode;
  final Map<String, String> headers;
  final List<int> bodyBytes;

  const EnvelopeHttpResponse({
    required this.statusCode,
    required this.headers,
    required this.bodyBytes,
  });

  Object? decodeJsonOrRaw() {
    final text = utf8.decode(bodyBytes, allowMalformed: true);
    try {
      return jsonDecode(text);
    } on FormatException {
      return {'raw': text};
    }
  }
}

/// 探针执行结果。
class ProbeResult {
  final bool ok;
  final String label;
  final Object? plaintext;
  final String? error;

  const ProbeResult._({
    required this.ok,
    required this.label,
    this.plaintext,
    this.error,
  });

  factory ProbeResult.success(String label, Object? plaintext) =>
      ProbeResult._(ok: true, label: label, plaintext: plaintext);

  factory ProbeResult.failure(String label, Object error) =>
      ProbeResult._(ok: false, label: label, error: error.toString());

  @override
  String toString() => ok
      ? 'OK $label: $plaintext'
      : 'FAIL $label: $error';
}

/// 内置协议探针。无副作用，除非调用方显式注入 transport 并调用方法。
class EnvelopeProbe {
  EnvelopeProbe({
    required this.trace,
    required this.proofProvider,
    this.transport,
    this.endpoints = const GeelyEndpoints(),
    this.pkg = 'com.heihei.car',
    this.platform = 'ios',
    this.deviceSn,
    this.appVersionCode,
    this.cloudToken,
  });

  final ProtocolTrace trace;
  final GeelyProofProvider proofProvider;
  final EnvelopeTransport? transport;
  final GeelyEndpoints endpoints;
  final String pkg;
  final String platform;
  final String? deviceSn;
  final String? appVersionCode;
  final String? cloudToken;

  CloudHandshakeSession? _session;
  ECPrivateKey? _clientPrivateKey;

  CloudHandshakeSession? get session => _session;
  bool get hasSession => _session != null && !_session!.isExpired;

  static const blockedPaths = <String>{
    '/v1/control/send',
    '/v1/control/logs',
  };

  CloudEnvelopePlanner get _planner => CloudEnvelopePlanner(
        proofProvider: proofProvider,
        pkg: pkg,
        platform: platform,
        appVersionCode: appVersionCode,
        deviceSn: deviceSn,
        cloudToken: cloudToken,
      );

  void _requireTransport() {
    if (transport == null) {
      throw const GeelyProtocolException('未注入网络传输层，探针不会发送任何请求');
    }
  }

  /// 执行握手：生成临时 P-256 密钥对 → 构造握手请求 → 发送 → 解析响应 → 派生会话密钥。
  /// 每一步的明文都会写入 trace。
  Future<ProbeResult> runHandshake({String? accessCode}) async {
    const label = 'CloudEnvelope 握手';
    try {
      _requireTransport();
      if (deviceSn == null || deviceSn!.isEmpty) {
        throw const GeelyProtocolException('deviceSn 不能为空');
      }
      final pair = CloudP256.generateKeyPair();
      _clientPrivateKey = pair.privateKey;

      final request = await _planner.prepareHandshake(
        clientPublicKey: pair.publicKey,
        accessCode: accessCode,
      );
      trace.addRequest(
        label: 'POST ${endpoints.handshakePath}（握手明文）',
        headers: const {'content-type': 'application/json'},
        body: request.toJson(),
      );

      final response = await transport!.send(
        uri: endpoints.resolve(endpoints.handshakePath),
        method: 'POST',
        headers: const {'content-type': 'application/json'},
        body: jsonEncode(request.toJson()),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GeelyProtocolException('握手返回 HTTP ${response.statusCode}');
      }

      final parsed = _parseHandshakeResponse(response.decodeJsonOrRaw());
      _session = CloudHandshakeSession.fromResponse(
        sessionId: parsed.sessionId,
        serverPub: parsed.serverPub,
        serverTsMs: parsed.serverTsMs,
        expiresAtMs: parsed.expiresAtMs,
        clientPrivateKey: _clientPrivateKey!,
      );

      trace.addPlaintext(
        label: '握手响应（明文）',
        data: parsed.toJson(),
        note: '时钟偏差 ${_session!.clockSkew.inMilliseconds}ms，'
            '会话有效期至 ${_session!.localExpiresAt.toIso8601String()}',
      );
      return ProbeResult.success(label, parsed.toJson());
    } catch (error) {
      trace.addError(label: label, error: error);
      return ProbeResult.failure(label, error);
    }
  }

  /// 对只读端点发送加密请求并解密响应。明文会写入 trace。
  Future<ProbeResult> sendEncrypted({
    required String path,
    Map<String, Object?> jsonBody = const {},
  }) async {
    final label = '加密请求 $path';
    try {
      _requireTransport();
      if (blockedPaths.contains(path) || path.startsWith('/v1/control/')) {
        throw const GeelyProtocolException('探针禁止发送任何车控指令');
      }
      final current = _session;
      if (current == null || current.isExpired) {
        throw const GeelyProtocolException('会话不存在或已过期，请先运行握手');
      }

      trace.addPlaintext(
        label: '$path 明文请求体（加密前）',
        data: jsonBody,
      );

      final plan = await _planner.prepareEncryptedRequest(
        session: current,
        uri: endpoints.resolve(path),
        jsonBody: jsonBody,
      );
      trace.addRequest(
        label: 'POST $path（CloudEnvelope 密文）',
        headers: plan.headers,
        body: plan.body,
      );

      final response = await transport!.send(
        uri: plan.uri,
        method: plan.method,
        headers: plan.headers,
        body: jsonEncode(plan.body),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GeelyProtocolException('加密请求返回 HTTP ${response.statusCode}');
      }

      final decrypted = CloudEnvelopeDecoder.decrypt(
        session: current,
        proof: plan.headers['x-client-proof'] ?? '',
        responseBytes: response.bodyBytes,
        headers: response.headers,
      );
      final plaintext = decrypted.json();
      trace.addPlaintext(
        label: '$path 明文响应（解密后）',
        data: plaintext,
        note: 'HTTP ${response.statusCode}',
      );
      return ProbeResult.success(label, plaintext);
    } catch (error) {
      trace.addError(label: label, error: error);
      return ProbeResult.failure(label, error);
    }
  }
}

class _ParsedHandshake {
  final String sessionId;
  final String serverPub;
  final int serverTsMs;
  final int? expiresAtMs;

  const _ParsedHandshake({
    required this.sessionId,
    required this.serverPub,
    required this.serverTsMs,
    required this.expiresAtMs,
  });

  Map<String, Object?> toJson() => {
        'sessionId': sessionId,
        'serverPub': serverPub.length > 24
            ? '${serverPub.substring(0, 24)}…(len=${serverPub.length})'
            : serverPub,
        'serverTsMs': serverTsMs,
        'expiresAtMs': expiresAtMs,
      };
}

_ParsedHandshake _parseHandshakeResponse(Object? raw) {
  if (raw is! Map) {
    throw GeelyProtocolException('握手响应不是 JSON 对象');
  }
  // 兼容 data 包装。
  final map = (raw['data'] is Map ? raw['data'] : raw) as Map;
  Object? pick(String key) {
    if (map.containsKey(key)) return map[key];
    // 兼容驼峰/下划线差异。
    final lowered = key.toLowerCase().replaceAll('_', '');
    for (final entry in map.entries) {
      if (entry.key.toString().toLowerCase().replaceAll('_', '') == lowered) {
        return entry.value;
      }
    }
    return null;
  }

  final sessionId = pick('sessionId');
  final serverPub = pick('serverPub');
  final serverTsMs = pick('serverTsMs');
  final expiresAtMs = pick('expiresAtMs');
  if (sessionId is! String || sessionId.isEmpty) {
    throw GeelyProtocolException('握手响应缺少 sessionId');
  }
  if (serverPub is! String || serverPub.isEmpty) {
    throw GeelyProtocolException('握手响应缺少 serverPub');
  }
  final ts = serverTsMs is num ? serverTsMs.toInt() : int.tryParse('$serverTsMs');
  if (ts == null) {
    throw GeelyProtocolException('握手响应缺少有效 serverTsMs');
  }
  final exp = expiresAtMs is num
      ? expiresAtMs.toInt()
      : int.tryParse('$expiresAtMs');
  return _ParsedHandshake(
    sessionId: sessionId,
    serverPub: serverPub,
    serverTsMs: ts,
    expiresAtMs: exp,
  );
}
