// ignore_for_file: avoid_library_directives
/// dart:io 平台的原始 HTTP 调用。仅被 http_transport.dart 通过条件导入使用。
library;

import 'dart:convert';
import 'dart:io';

Future<Map<String, Object?>> httpSendJson({
  required Uri uri,
  required String method,
  required Map<String, String> headers,
  required String body,
  required Duration timeout,
  bool acceptAnyCertificate = false,
}) async {
  final client = HttpClient()..connectionTimeout = timeout;
  if (acceptAnyCertificate) {
    client.badCertificateCallback = (_, __, ___) => true;
  }
  try {
    final request = await client.openUrl(method, uri);
    headers.forEach(request.headers.set);
    if (body.isNotEmpty) {
      request.headers.contentType ??= ContentType.json;
      request.write(body);
    }
    final response = await request.close().timeout(timeout);
    final text = await response.transform(utf8.decoder).join();
    Object? json;
    try {
      json = text.isEmpty ? null : jsonDecode(text);
    } catch (_) {
      json = {'raw': text};
    }
    return {
      'statusCode': response.statusCode,
      'json': json is Map ? Map<String, Object?>.from(json) : {'value': json},
    };
  } finally {
    client.close();
  }
}

/// 返回原始响应字节的底层调用，供 CloudEnvelope 探针解密使用。
Future<Map<String, Object?>> httpSendRawBytes({
  required Uri uri,
  required String method,
  required Map<String, String> headers,
  required String body,
  required Duration timeout,
  bool acceptAnyCertificate = false,
}) async {
  final client = HttpClient()..connectionTimeout = timeout;
  if (acceptAnyCertificate) {
    client.badCertificateCallback = (_, __, ___) => true;
  }
  try {
    final request = await client.openUrl(method, uri);
    headers.forEach(request.headers.set);
    if (body.isNotEmpty) {
      request.headers.contentType ??= ContentType.json;
      request.write(body);
    }
    final response = await request.close().timeout(timeout);
    final bytes = await response.fold<List<int>>(<int>[], (acc, chunk) {
      acc.addAll(chunk);
      return acc;
    });
    final responseHeaders = <String, String>{};
    response.headers.forEach((name, values) {
      responseHeaders[name] = values.join(',');
    });
    return {
      'statusCode': response.statusCode,
      'headers': responseHeaders,
      'bytes': bytes,
    };
  } finally {
    client.close();
  }
}
