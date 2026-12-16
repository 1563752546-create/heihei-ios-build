import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// 旧 IPA 中 LocalSigner.computeCaSignature 的规范化实现。
///
/// 已从 ARM64 机器码确认：
/// 1. 请求方法转大写；
/// 2. 读取 x-ca-signature-headers，按逗号拆分并排序；
/// 3. 每个签名头去除首尾空白；
/// 4. 路径保留查询串，但去掉 fragment；
/// 5. 使用 HMAC-SHA256 计算签名，再 Base64 编码。
///
/// 密钥来源和真实请求头内容仍需后续确认，本类不保存任何内置密钥。
class CaSignatureCanonicalizer {
  const CaSignatureCanonicalizer();

  static const signedHeadersKey = 'x-ca-signature-headers';

  String canonicalString({
    required String method,
    required String url,
    required Map<String, String> headers,
  }) {
    if (method.trim().isEmpty) {
      throw ArgumentError.value(method, 'method', '不能为空');
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority) {
      throw ArgumentError.value(url, 'url', '必须是绝对 URL');
    }
    final names = signedHeaderNames(headers);
    if (names.isEmpty) {
      throw ArgumentError('缺少 $signedHeadersKey');
    }

    var path = uri.path.isEmpty ? '/' : uri.path;
    if (uri.hasQuery) path += '?${uri.query}';

    return '${method.toUpperCase()}\n'
        '$signedHeadersKey\n'
        '${names.join('\n')}\n'
        '$path';
  }

  List<String> signedHeaderNames(Map<String, String> headers) {
    final raw = _headerValue(headers, signedHeadersKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    final names = raw
        .split(',')
        .map((name) => name.trim().toLowerCase())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    for (final name in names) {
      if (_headerValue(headers, name) == null) {
        throw ArgumentError('签名头 $name 没有对应值');
      }
    }
    return names;
  }

  String sign({
    required String method,
    required String url,
    required Map<String, String> headers,
    required String secret,
  }) {
    if (secret.isEmpty) {
      throw ArgumentError.value(secret, 'secret', '不能为空');
    }
    final canonical =
        canonicalString(method: method, url: url, headers: headers);
    return base64Encode(
        _hmacSha256(utf8.encode(secret), utf8.encode(canonical)));
  }

  Map<String, String> signedHeaders({
    required String method,
    required String url,
    required Map<String, String> headers,
    required String secret,
  }) {
    final result = Map<String, String>.from(headers);
    // 头值顺序由调用方按 AOT 固定字符串提供，禁止用 canonical 的排序覆盖。
    // canonicalString 内部仍会排序，签名结果与头值顺序无关。
    if (_headerValue(result, signedHeadersKey) == null ||
        _headerValue(result, signedHeadersKey)!.trim().isEmpty) {
      throw ArgumentError('缺少 $signedHeadersKey');
    }
    result.remove('x-ca-signature');
    result['x-ca-signature'] = sign(
      method: method,
      url: url,
      headers: result,
      secret: secret,
    );
    return result;
  }

  static String? _headerValue(Map<String, String> headers, String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower) return entry.value.trim();
    }
    return null;
  }

  static Uint8List _hmacSha256(List<int> key, List<int> message) =>
      Uint8List.fromList(Hmac(sha256, key).convert(message).bytes);
}
