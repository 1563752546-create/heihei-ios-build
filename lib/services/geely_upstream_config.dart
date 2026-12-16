/// 从旧 IPA AOT 恢复的吉利上游签名配置。
///
/// 这些常量只用于离线请求计划与测试。工程不会自动选择配置、不会登录，
/// 也不会向真实车辆发送指令。
library;

import 'ca_signer.dart';
import 'tsp_signer.dart';

class GeelyUcCaConfig {
  final String caKey;
  final String caSecret;
  final String appCode;
  final String appId;
  final String tenantId;
  final String appVersion;

  const GeelyUcCaConfig({
    this.caKey = '204397973',
    this.caSecret = 'nLTrIjIPmri2h3eijwsz9QkR4a5Vdw6q',
    this.appCode = 'geely-app-user',
    this.appId = '4694127a1c194f15ad3b52218c340b0e',
    this.tenantId = 'GEELY',
    this.appVersion = '3.55.0',
  });

  /// 头值顺序取自 AOT 中的固定字符串，必须原样发送，不能用字母序覆盖。
  /// canonical string 内部的排序由 [CaSignatureCanonicalizer] 负责。
  List<String> get signedHeaderNames => const [
        'gl_user_id',
        'x-ca-appcode',
        'x-ca-nonce',
        'x-ca-timestamp',
        'x-ca-key',
      ];

  Map<String, String> baseHeaders({String userId = ''}) => {
        'x-ca-appcode': appCode,
        'x-ca-key': caKey,
        'x-ca-nonce': '',
        'x-ca-timestamp': '',
        'gl_user_id': userId,
      };

  Map<String, String> sign({
    required String method,
    required String url,
    required Map<String, String> headers,
    required String nonce,
    required String timestamp,
    String userId = '',
  }) {
    final enriched = Map<String, String>.from(headers)
      ..addAll(baseHeaders(userId: userId))
      ..['x-ca-nonce'] = nonce
      ..['x-ca-timestamp'] = timestamp
      ..['x-ca-signature-headers'] = signedHeaderNames.join(',');
    return const CaSignatureCanonicalizer().signedHeaders(
      method: method,
      url: url,
      headers: enriched,
      secret: caSecret,
    );
  }
}

class GeelyTocCaConfig {
  final String caKey;
  final String caSecret;
  final String appCode;
  final String riskAppCode;
  final String cid;
  final String salt;
  final String appVersion;
  final String sweetAppSignature;

  const GeelyTocCaConfig({
    this.caKey = '204397973',
    this.caSecret = 'nLTrIjIPmri2h3eijwsz9QkR4a5Vdw6q',
    this.appCode = 'SWGeelyCode',
    this.riskAppCode = 'GEELY_APPCODE_MAIN',
    this.cid = 'BLqo2nmmoPgGuJtFDWlUjRI2b1b',
    this.salt = "0]3K@'9MK+6Jf",
    this.appVersion = '4.3.5',
    this.sweetAppSignature = '4a25003cfda7f61bc387c182551d5681',
  });

  /// 头值顺序取自 AOT 中的固定字符串，必须原样发送，不能用字母序覆盖。
  List<String> get signedHeaderNames => const [
        'gl_user_id',
        'x-ca-appcode',
        'x-ca-nonce',
        'x-ca-key',
        'x-ca-timestamp',
      ];

  Map<String, String> baseHeaders({String userId = ''}) => {
        'x-ca-appcode': appCode,
        'x-ca-key': caKey,
        'x-ca-nonce': '',
        'x-ca-timestamp': '',
        'gl_user_id': userId,
      };

  Map<String, String> sign({
    required String method,
    required String url,
    required Map<String, String> headers,
    required String nonce,
    required String timestamp,
    String userId = '',
  }) {
    final enriched = Map<String, String>.from(headers)
      ..addAll(baseHeaders(userId: userId))
      ..['x-ca-nonce'] = nonce
      ..['x-ca-timestamp'] = timestamp
      ..['x-ca-signature-headers'] = signedHeaderNames.join(',');
    return const CaSignatureCanonicalizer().signedHeaders(
      method: method,
      url: url,
      headers: enriched,
      secret: caSecret,
    );
  }
}

class GeelySncTspConfig {
  final String appId;
  final String signatureVersion;
  final String fallbackSignSecret;
  final String signatureHeader;

  const GeelySncTspConfig({
    this.appId = 'GEELYCNCH001M0001',
    this.signatureVersion = '2.1',
    this.fallbackSignSecret = 'e70024ed24bda3cbd4a6295ed3fac5aa',
    this.signatureHeader = 'x-signature',
  });

  TspSignatureCanonicalizer get canonicalizer =>
      const TspSignatureCanonicalizer();

  Map<String, String> baseHeaders({required String nonce}) => {
        'x-api-signature-nonce': nonce,
        'x-api-signature-version': signatureVersion,
      };

  Map<String, String> sign({
    required String method,
    required String url,
    required Map<String, String> headers,
    required String nonce,
    String body = '',
    String contentType = '',
    String? signSecret,
  }) {
    final enriched = Map<String, String>.from(headers)
      ..addAll(baseHeaders(nonce: nonce));
    final signature = canonicalizer.sign(
      method: method,
      url: url,
      secret: signSecret ?? fallbackSignSecret,
      body: body,
      contentType: contentType,
      headers: enriched,
    );
    return enriched..[signatureHeader] = signature;
  }
}
