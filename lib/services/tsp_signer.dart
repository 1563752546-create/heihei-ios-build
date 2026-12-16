import 'dart:convert';

import 'package:crypto/crypto.dart';

/// 旧 IPA 中 LocalSigner.computeTspSignature 的规范化实现。
///
/// 规范化顺序：
/// 1. 额外签名头按小写 key 排序，过滤排除头和空值，写成 key:value\n；
/// 2. 非空查询串追加一行；
/// 3. JSON 请求体重新编码后计算 MD5，再 Base64，追加一行；
/// 4. 请求方法大写、签名路径。
///
/// 算法和拼接顺序来自 ARM64 机器码。密钥及真实调用参数仍须验证。
class TspSignatureCanonicalizer {
  const TspSignatureCanonicalizer({
    this.excludedHeaders = const {
      'authorization',
      'accept',
      'x-ca-signature',
      'x-ca-signature-headers',
    },
    this.excludedHeaderPrefixes = const {'x-api', 'x-ca-'},
  });

  /// 已从旧 IPA 的 TSP 闭包恢复：排除 authorization、Accept、X-api 前缀、
  /// x-ca-signature、x-ca-signature-headers 和 x-ca- 前缀。
  final Set<String> excludedHeaders;
  final Set<String> excludedHeaderPrefixes;

  String canonicalString({
    required String method,
    required String url,
    required String secret,
    String body = '',
    String contentType = '',
    Map<String, String> headers = const {},
  }) {
    if (method.trim().isEmpty) {
      throw ArgumentError.value(method, 'method', '不能为空');
    }
    if (secret.isEmpty) {
      throw ArgumentError.value(secret, 'secret', '不能为空');
    }
    final buffer = StringBuffer();
    buffer.write(_canonicalHeaderBlock(headers));
    final query = canonicalQuery(url);
    if (query.isNotEmpty) {
      buffer
        ..write(query)
        ..write('\n');
    }
    final bodyHash = canonicalBody(body, contentType);
    if (bodyHash.isNotEmpty) {
      buffer
        ..write(bodyHash)
        ..write('\n');
    }
    buffer
      ..write(method.toUpperCase())
      ..write('\n')
      ..write(signPath(url));
    return buffer.toString();
  }

  String sign({
    required String method,
    required String url,
    required String secret,
    String body = '',
    String contentType = '',
    Map<String, String> headers = const {},
  }) {
    final canonical = canonicalString(
      method: method,
      url: url,
      secret: secret,
      body: body,
      contentType: contentType,
      headers: headers,
    );
    return base64Encode(
      Hmac(sha256, utf8.encode(secret)).convert(utf8.encode(canonical)).bytes,
    );
  }

  String _canonicalHeaderBlock(Map<String, String> headers) {
    final excluded =
        excludedHeaders.map((value) => value.toLowerCase()).toSet();
    final prefixes =
        excludedHeaderPrefixes.map((value) => value.toLowerCase()).toList();
    final normalized = <String, String>{};
    for (final entry in headers.entries) {
      final key = entry.key.toLowerCase();
      final excludedByPrefix = prefixes.any((prefix) => key.startsWith(prefix));
      if (excluded.contains(key) || excludedByPrefix || entry.value.isEmpty) {
        continue;
      }
      normalized[key] = entry.value;
    }
    final keys = normalized.keys.toList()..sort();
    return keys.map((key) => '$key:${normalized[key]}\n').join();
  }

  String canonicalQuery(String url) {
    final queryStart = url.indexOf('?');
    if (queryStart < 0) return '';
    var query = url.substring(queryStart + 1);
    final fragmentStart = query.indexOf('#');
    if (fragmentStart >= 0) query = query.substring(0, fragmentStart);
    if (query.isEmpty) return '';

    final pairs = <(String, String)>[];
    for (final part in query.split('&')) {
      if (part.isEmpty) continue;
      final equals = part.indexOf('=');
      final key = equals < 0 ? part : part.substring(0, equals);
      final rawValue = equals < 0 ? '' : part.substring(equals + 1);
      pairs.add((key, _decodeQueryValue(rawValue)));
    }
    pairs.sort((a, b) => a.$1.compareTo(b.$1));
    return pairs.map((pair) => '${pair.$1}=${pair.$2}').join('&');
  }

  static String _decodeQueryValue(String value) => value
      .replaceAll('%2A', '*')
      .replaceAll('%2F', '/')
      .replaceAll('%3F', '?');

  String canonicalBody(String body, String contentType) {
    if (body.isEmpty) return '';
    final type = contentType.toLowerCase();
    final isJson = type.contains('application/json') ||
        (type.startsWith('application/') && type.contains('json'));
    if (!isJson) return '';
    var canonical = body.trim();
    if (!canonical.startsWith('{') && !canonical.startsWith('[')) return '';
    if (canonical.startsWith('{') || canonical.startsWith('[')) {
      canonical = jsonEncode(jsonDecode(canonical));
    }
    return base64Encode(md5.convert(utf8.encode(canonical)).bytes);
  }

  String signPath(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null && uri.path.isNotEmpty) return uri.path;
    var path = url.split('?').first;
    final suffix = path.lastIndexOf('.com');
    if (suffix >= 0) path = path.substring(suffix + 4);
    return path;
  }
}
