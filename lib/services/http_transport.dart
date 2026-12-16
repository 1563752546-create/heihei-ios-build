/// 真实 HTTP 传输层（诊断用，默认不启用）。
///
/// 通过条件导入在原生端使用 dart:io、在 Web 端使用不发送请求的占位实现。
/// 安全约束：
/// 1. 车控路径 /v1/control/send 无论任何配置都会被拒绝；
/// 2. 只有调用方显式构造并注入本传输层，请求才会真正发出；
/// 3. [acceptAnyCertificate] 仅用于诊断自签名证书，默认关闭。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'envelope_probe.dart' show EnvelopeHttpResponse, EnvelopeTransport;
import 'geely_protocol.dart';

import 'http_transport_io.dart'
    if (dart.library.html) 'http_transport_stub.dart';

class HttpGeelyTransport implements GeelyTransport {
  HttpGeelyTransport({
    this.timeout = const Duration(seconds: 20),
    this.acceptAnyCertificate = false,
  });

  final Duration timeout;
  final bool acceptAnyCertificate;

  static const blockedPaths = <String>{'/v1/control/send'};

  @override
  Future<GeelyResponse> send(
    GeelyRequestPlan request,
    Map<String, String> headers,
  ) async {
    if (blockedPaths.contains(request.uri.path)) {
      throw const GeelyProtocolException('诊断传输层禁止发送车控指令，未发出任何请求');
    }
    final body = jsonEncode(request.body);
    final result = await httpSendJson(
      uri: request.uri,
      method: request.method,
      headers: headers,
      body: body,
      timeout: timeout,
      acceptAnyCertificate: acceptAnyCertificate,
    );
    final statusCode = result['statusCode'] as int? ?? 0;
    final json = result['json'];
    return GeelyResponse(
      statusCode,
      json is Map<String, Object?> ? json : <String, Object?>{'value': json},
    );
  }
}

/// 供 CloudEnvelope 探针使用的原始 HTTP 传输层。
///
/// 返回原始响应字节，让探针在 App 内部完成 AES-GCM 解密——
/// 这是网络层抓包（只能看到密文）做不到的。
/// 车控路径的拦截由 [EnvelopeProbe] 负责，这里不提供任何车控专用入口。
class HttpEnvelopeTransport implements EnvelopeTransport {
  HttpEnvelopeTransport({
    this.timeout = const Duration(seconds: 20),
    this.acceptAnyCertificate = false,
  });

  final Duration timeout;
  final bool acceptAnyCertificate;

  @override
  Future<EnvelopeHttpResponse> send({
    required Uri uri,
    required String method,
    required Map<String, String> headers,
    required String body,
  }) async {
    final result = await httpSendRawBytes(
      uri: uri,
      method: method,
      headers: headers,
      body: body,
      timeout: timeout,
      acceptAnyCertificate: acceptAnyCertificate,
    );
    final rawHeaders = result['headers'];
    final rawBytes = result['bytes'];
    return EnvelopeHttpResponse(
      statusCode: result['statusCode'] as int? ?? 0,
      headers: rawHeaders is Map<String, String>
          ? rawHeaders
          : <String, String>{},
      bodyBytes: rawBytes is List<int>
          ? Uint8List.fromList(rawBytes)
          : <int>[],
    );
  }
}
