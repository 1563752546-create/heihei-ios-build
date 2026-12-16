/// 吉利云 CloudEnvelope 的离线恢复实现。
///
/// 本模块只实现 proof、握手数据结构、P-256 ECDH、AES-GCM 和请求/响应组装。
/// 它不包含网络传输，也不会自动发送请求。真实 proof 通过
/// [GeelyProofProvider] 注入；未注入时拒绝生成握手或加密请求。
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:pointycastle/export.dart';

import 'geely_protocol.dart' show GeelyProtocolException;

const _maxClockSkew = Duration(milliseconds: 250);
const _defaultSessionLifetime = Duration(hours: 1);
const _compactNonceLength = 24;

final _secureRandom = Random.secure();

Uint8List _copyBytes(List<int> value) => Uint8List.fromList(value);

Uint8List _randomBytes(int length) {
  final result = Uint8List(length);
  for (var i = 0; i < length; i++) {
    result[i] = _secureRandom.nextInt(256);
  }
  return result;
}

String _hex(List<int> bytes) =>
    bytes.map((value) => value.toRadixString(16).padLeft(2, '0')).join();

Never _fail(String message) => throw GeelyProtocolException(message);

void _require(bool condition, String message) {
  if (!condition) _fail(message);
}

/// 原生 `signCloudRequest` 方法通道的 Dart 侧抽象。
///
/// 旧 IPA 中该证明由 SecurityGuard 生成，输入包含 nonce、ts、body 的
/// SHA-256 hex 和包名。实现必须还原旧协议，不能用固定 proof 代替。
abstract interface class GeelyProofProvider {
  Future<String> signCloudRequest({
    required String nonce,
    required String ts,
    required String digestHex,
    required String pkg,
  });
}

/// 默认实现明确拒绝生成 proof，防止应用误以为已经可以访问真实云服务。
class UnavailableGeelyProofProvider implements GeelyProofProvider {
  const UnavailableGeelyProofProvider();

  @override
  Future<String> signCloudRequest({
    required String nonce,
    required String ts,
    required String digestHex,
    required String pkg,
  }) async {
    _fail('x-client-proof provider 尚未注入，未生成任何握手或加密请求');
  }
}

/// 旧 IPA 在 iOS/OHOS 非测试分支使用的纯 Dart `x-client-proof` 实现。
///
/// 已从 Dart 3.12.2 AOT 快照恢复：
/// `HMAC-SHA256(decodedKey, UTF8("$nonce|$ts|$pkg|$digestHex"))`。
/// 48 字节常量按 `decoded[i] = encoded[i] ^ ((i * 29 + 0x5a) & 0xff)`
/// 解码。这里只实现密码学证明，不执行登录、握手或车控网络请求。
class GeelyDartProofProvider implements GeelyProofProvider {
  const GeelyDartProofProvider();

  // AOT 对象池 pp+0x4210 指向的 48 元素 ImmutableArray。
  static const List<int> _encodedKey = <int>[
    25,
    56,
    241,
    250,
    159,
    188,
    66,
    71,
    117,
    43,
    58,
    221,
    194,
    130,
    170,
    119,
    93,
    117,
    30,
    217,
    235,
    209,
    171,
    195,
    32,
    124,
    1,
    30,
    212,
    201,
    173,
    229,
    152,
    94,
    120,
    43,
    12,
    252,
    207,
    167,
    160,
    171,
    119,
    99,
    50,
    21,
    249,
    229,
  ];

  static Uint8List _decodeKey() {
    final key = Uint8List(_encodedKey.length);
    for (var i = 0; i < key.length; i++) {
      key[i] = _encodedKey[i] ^ ((i * 29 + 0x5a) & 0xff);
    }
    return key;
  }

  @override
  Future<String> signCloudRequest({
    required String nonce,
    required String ts,
    required String digestHex,
    required String pkg,
  }) async {
    _require(nonce.isNotEmpty && !nonce.contains('|'), 'proof nonce 无效');
    _require(RegExp(r'^[0-9]+$').hasMatch(ts), 'proof ts 必须是秒级时间戳');
    _require(pkg.isNotEmpty && !pkg.contains('|'), 'proof pkg 无效');
    _require(
      RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(digestHex),
      'proof digestHex 必须是 64 位 SHA-256 hex',
    );
    final key = _decodeKey();
    try {
      final message = utf8.encode('$nonce|$ts|$pkg|$digestHex');
      return crypto.Hmac(crypto.sha256, key).convert(message).toString();
    } finally {
      _zero(key);
    }
  }
}

class CloudEnvelopeKeys {
  final Uint8List clientToServer;
  final Uint8List serverToClient;

  const CloudEnvelopeKeys._(this.clientToServer, this.serverToClient);

  /// 按旧 IPA 的规则从 ECDH 共享点 x 坐标派生方向性密钥。
  ///
  /// 输入会被清零，调用方不要复用这块共享密钥内存。
  factory CloudEnvelopeKeys.deriveFromSharedSecret(List<int> sharedSecret) {
    _require(sharedSecret.isNotEmpty, 'ECDH 共享密钥不能为空');
    final secret = _copyBytes(sharedSecret);
    try {
      final prk = _hmacSha256(secret, const <int>[]);
      return CloudEnvelopeKeys._(
        _hmacSha256(prk, <int>[...utf8.encode('geely-cloud-c2s-v1'), 0x02]),
        _hmacSha256(prk, <int>[...utf8.encode('geely-cloud-s2c-v1'), 0x02]),
      );
    } finally {
      _zero(secret);
    }
  }

  static Uint8List _hmacSha256(List<int> key, List<int> message) =>
      Uint8List.fromList(
          crypto.Hmac(crypto.sha256, key).convert(message).bytes);
}

class CloudAesGcm {
  const CloudAesGcm._();

  /// AES-256-GCM：输出 ciphertext || 16 字节 Tag。
  ///
  /// [iv] 可注入仅用于标准向量测试；正式请求应使用 [randomIv]。
  static Uint8List encrypt({
    required List<int> key,
    required List<int> plaintext,
    required List<int> aad,
    required List<int> iv,
  }) {
    _validateKey(key);
    _require(iv.isNotEmpty, 'AES-GCM nonce 不能为空');
    final cipher = GCMBlockCipher(AESEngine());
    cipher.init(
      true,
      AEADParameters(
          KeyParameter(_copyBytes(key)), 128, _copyBytes(iv), _copyBytes(aad)),
    );
    return _copyBytes(cipher.process(_copyBytes(plaintext)));
  }

  static Uint8List decrypt({
    required List<int> key,
    required List<int> ciphertextWithTag,
    required List<int> aad,
    required List<int> iv,
  }) {
    _validateKey(key);
    _require(iv.isNotEmpty, 'AES-GCM nonce 不能为空');
    _require(
      ciphertextWithTag.length >= 16,
      'AES-GCM 密文必须包含 16 字节 Tag',
    );
    final cipher = GCMBlockCipher(AESEngine());
    try {
      cipher.init(
        false,
        AEADParameters(KeyParameter(_copyBytes(key)), 128, _copyBytes(iv),
            _copyBytes(aad)),
      );
      return _copyBytes(cipher.process(_copyBytes(ciphertextWithTag)));
    } on ArgumentError {
      _fail('AES-GCM 认证失败，密文、Tag 或 AAD 不匹配');
    } on InvalidCipherTextException {
      _fail('AES-GCM 认证失败，密文、Tag 或 AAD 不匹配');
    }
  }

  static Uint8List randomIv([int length = 12]) => _randomBytes(length);

  /// 普通加密 HTTP body 使用的两个 Base64 字段。
  static Map<String, String> encryptJsonParts({
    required List<int> key,
    required List<int> plaintext,
    required List<int> aad,
    List<int>? iv,
  }) {
    final actualIv = iv == null ? randomIv() : _copyBytes(iv);
    final encrypted = encrypt(
      key: key,
      plaintext: plaintext,
      aad: aad,
      iv: actualIv,
    );
    return {
      'iv': base64Encode(actualIv),
      'cipher': base64Encode(encrypted),
    };
  }

  /// 旧实现另有 base64(iv) + base64(cipher||tag) 的直接拼接格式。
  static String encryptCompactBase64({
    required List<int> key,
    required List<int> plaintext,
    required List<int> aad,
    List<int>? iv,
  }) {
    final parts = encryptJsonParts(
      key: key,
      plaintext: plaintext,
      aad: aad,
      iv: iv,
    );
    return '${parts['iv']}${parts['cipher']}';
  }

  static Uint8List decryptCompactBytes({
    required List<int> key,
    required List<int> compactBytes,
    required List<int> aad,
  }) {
    _require(
      compactBytes.length > _compactNonceLength,
      'compact encrypted payload too short',
    );
    return decrypt(
      key: key,
      iv: compactBytes.sublist(0, _compactNonceLength),
      ciphertextWithTag: compactBytes.sublist(_compactNonceLength),
      aad: aad,
    );
  }
}

/// P-256/secp256r1 点与密钥编解码。
class CloudP256 {
  static final ECDomainParameters parameters = ECCurve_secp256r1();

  static bool _isOnCurve(ECPoint point) {
    if (point.isInfinity || point.x == null || point.y == null) return false;
    final field = parameters.curve.fieldSize;
    final modulus = BigInt.one << field;
    final x = point.x!.toBigInteger()!;
    final y = point.y!.toBigInteger()!;
    if (x < BigInt.zero || y < BigInt.zero || x >= modulus || y >= modulus) {
      return false;
    }
    final fieldX = point.x!;
    final fieldY = point.y!;
    final left = fieldY.square();
    final right = fieldX * fieldX * fieldX +
        parameters.curve.a! * fieldX +
        parameters.curve.b!;
    return left == right;
  }

  static AsymmetricKeyPair<ECPublicKey, ECPrivateKey> generateKeyPair() {
    // 直接采样私钥，避免依赖 PointyCastle 的 SecureRandom 注册表。
    BigInt d;
    do {
      d = _bigInt(_randomBytes(32));
    } while (d <= BigInt.zero || d >= parameters.n);
    final privateKey = ECPrivateKey(d, parameters);
    final publicKey = ECPublicKey(parameters.G * d, parameters);
    return AsymmetricKeyPair<ECPublicKey, ECPrivateKey>(publicKey, privateKey);
  }

  static Uint8List encodePublicKey(ECPublicKey publicKey) {
    final point = publicKey.Q;
    if (point == null) _fail('P-256 公钥点为空');
    final x = _fixedBytes(point.x!.toBigInteger()!, 32);
    final y = _fixedBytes(point.y!.toBigInteger()!, 32);
    return Uint8List.fromList(<int>[0x04, ...x, ...y]);
  }

  static String encodePublicKeyBase64(ECPublicKey publicKey) =>
      base64Encode(encodePublicKey(publicKey));

  static ECPublicKey decodePublicKeyBase64(String encoded) {
    final bytes = _decodeBase64(encoded, 'serverPub');
    _require(
      bytes.length == 65 && bytes.first == 0x04,
      'serverPub 必须是 65 字节未压缩 P-256 点（Base64）',
    );
    final point = parameters.curve.createPoint(
      _bigInt(bytes.sublist(1, 33)),
      _bigInt(bytes.sublist(33, 65)),
      false,
    );
    _require(_isOnCurve(point), 'serverPub 不在 P-256 曲线上');
    return ECPublicKey(point, parameters);
  }

  static Uint8List deriveSharedSecret({
    required ECPrivateKey privateKey,
    required ECPublicKey peerPublicKey,
  }) {
    _require(
      privateKey.parameters == parameters,
      'ECDH 私钥不是 P-256 曲线',
    );
    _require(
      peerPublicKey.parameters == parameters,
      'ECDH 对端公钥不是 P-256 曲线',
    );
    _require(
      _isOnCurve(peerPublicKey.Q!),
      'ECDH 对端公钥点无效',
    );
    final agreement = ECDHBasicAgreement()..init(privateKey);
    final sharedX = agreement.calculateAgreement(peerPublicKey);
    return _fixedBytes(sharedX, 32);
  }
}

class CloudHandshakeRequest {
  final String clientPub;
  final String deviceSn;
  final String ts;
  final String nonce;
  final String pkg;
  final String proof;
  final String? accessCode;

  const CloudHandshakeRequest({
    required this.clientPub,
    required this.deviceSn,
    required this.ts,
    required this.nonce,
    required this.pkg,
    required this.proof,
    this.accessCode,
  });

  Map<String, Object?> toJson() => {
        'clientPub': clientPub,
        'deviceSn': deviceSn,
        'ts': ts,
        'nonce': nonce,
        'pkg': pkg,
        'proof': proof,
        if (accessCode != null && accessCode!.isNotEmpty)
          'accessCode': accessCode,
      };

  /// proof 输入使用紧凑 JSON 的 SHA-256。
  String get digestHex => crypto.sha256
      .convert(utf8.encode(jsonEncode(toJsonWithoutProof())))
      .toString();

  Map<String, Object?> toJsonWithoutProof() => {
        'clientPub': clientPub,
        'deviceSn': deviceSn,
        'ts': ts,
        'nonce': nonce,
        'pkg': pkg,
        if (accessCode != null && accessCode!.isNotEmpty)
          'accessCode': accessCode,
      };
}

class CloudHandshakeSession {
  final String sessionId;
  final ECPublicKey serverPublicKey;
  final DateTime serverTime;
  final DateTime localExpiresAt;
  final Duration clockSkew;
  final CloudEnvelopeKeys keys;

  const CloudHandshakeSession._({
    required this.sessionId,
    required this.serverPublicKey,
    required this.serverTime,
    required this.localExpiresAt,
    required this.clockSkew,
    required this.keys,
  });

  bool get isExpired => isExpiredAt(DateTime.now());

  bool isExpiredAt(DateTime now) => !localExpiresAt.isAfter(now);

  /// 用服务端时间校准后的本地秒级时间戳，用于 x-enc-ts。
  String adjustedTimestamp([DateTime? now]) {
    final current = now ?? DateTime.now();
    final milliseconds =
        current.millisecondsSinceEpoch + clockSkew.inMilliseconds;
    return (milliseconds ~/ 1000).toString();
  }

  factory CloudHandshakeSession.fromResponse({
    required String sessionId,
    required String serverPub,
    required int serverTsMs,
    required int? expiresAtMs,
    required ECPrivateKey clientPrivateKey,
    DateTime? localNow,
  }) {
    _require(sessionId.isNotEmpty, '握手响应缺少 sessionId');
    final now = localNow ?? DateTime.now();
    final serverPublicKey = CloudP256.decodePublicKeyBase64(serverPub);
    final skew = Duration(
      milliseconds: serverTsMs - now.millisecondsSinceEpoch,
    );
    _require(
      skew.abs() <= _maxClockSkew,
      '服务端与本地时钟偏差超过 250 ms',
    );
    final shared = CloudP256.deriveSharedSecret(
      privateKey: clientPrivateKey,
      peerPublicKey: serverPublicKey,
    );
    final keys = CloudEnvelopeKeys.deriveFromSharedSecret(shared);
    _zero(shared);
    final lifetime = expiresAtMs == null
        ? _defaultSessionLifetime
        : Duration(milliseconds: expiresAtMs - serverTsMs);
    _require(lifetime > Duration.zero, '握手有效期必须大于当前时间');
    return CloudHandshakeSession._(
      sessionId: sessionId,
      serverPublicKey: serverPublicKey,
      serverTime: DateTime.fromMillisecondsSinceEpoch(serverTsMs, isUtc: true),
      localExpiresAt: now.add(lifetime),
      clockSkew: skew,
      keys: keys,
    );
  }
}

class CloudEncryptedRequestPlan {
  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final Map<String, String> body;

  const CloudEncryptedRequestPlan({
    required this.method,
    required this.uri,
    required this.headers,
    required this.body,
  });

  Map<String, Object?> toJson() => {
        'method': method,
        'url': uri.toString(),
        'headers': Map<String, String>.from(headers)
          ..remove('x-client-proof')
          ..remove('x-cloud-token'),
        'body': {'iv': body['iv'], 'cipher': '<redacted>'},
      };
}

/// 纯请求计划器：不持有 HTTP 客户端，不自动执行网络操作。
class CloudEnvelopePlanner {
  final GeelyProofProvider proofProvider;
  final String pkg;
  final String platform;
  final String? appVersionCode;
  final String? deviceSn;
  final String? cloudToken;

  const CloudEnvelopePlanner({
    this.proofProvider = const UnavailableGeelyProofProvider(),
    this.pkg = 'com.heihei.car',
    this.platform = 'ios',
    this.appVersionCode,
    this.deviceSn,
    this.cloudToken,
  });

  Future<CloudHandshakeRequest> prepareHandshake({
    required ECPublicKey clientPublicKey,
    String? accessCode,
    DateTime? now,
    List<int>? nonceBytes,
  }) async {
    _require(pkg.isNotEmpty, '包名不能为空');
    _require(deviceSn != null && deviceSn!.isNotEmpty, 'deviceSn 不能为空');
    final nonce =
        nonceBytes == null ? _hex(_randomBytes(16)) : _requireNonce(nonceBytes);
    final timestamp =
        ((now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000).toString();
    final unsigned = <String, Object?>{
      'clientPub': CloudP256.encodePublicKeyBase64(clientPublicKey),
      'deviceSn': deviceSn,
      'ts': timestamp,
      'nonce': nonce,
      'pkg': pkg,
      if (accessCode != null && accessCode.isNotEmpty) 'accessCode': accessCode,
    };
    final digestHex =
        crypto.sha256.convert(utf8.encode(jsonEncode(unsigned))).toString();
    final proof = await proofProvider.signCloudRequest(
      nonce: nonce,
      ts: timestamp,
      digestHex: digestHex,
      pkg: pkg,
    );
    _require(proof.isNotEmpty, 'x-client-proof 为空');
    return CloudHandshakeRequest(
      clientPub: unsigned['clientPub']! as String,
      deviceSn: deviceSn!,
      ts: timestamp,
      nonce: nonce,
      pkg: pkg,
      proof: proof,
      accessCode: accessCode,
    );
  }

  Future<CloudEncryptedRequestPlan> prepareEncryptedRequest({
    required CloudHandshakeSession session,
    required Uri uri,
    required Map<String, Object?> jsonBody,
    String method = 'POST',
    DateTime? now,
    List<int>? nonceBytes,
    List<int>? iv,
  }) async {
    final requestTime = now ?? DateTime.now();
    _require(
      !session.isExpiredAt(requestTime),
      'CloudEnvelope 会话已过期',
    );
    _require(
      method.toUpperCase() == 'POST',
      '当前恢复的加密请求仅支持 POST',
    );
    final normalizedMethod = method.toUpperCase();
    final nonce =
        nonceBytes == null ? _hex(_randomBytes(16)) : _requireNonce(nonceBytes);
    final timestamp = session.adjustedTimestamp(requestTime);
    final plaintext = Uint8List.fromList(
      utf8.encode(jsonEncode(jsonBody)),
    );
    final digestHex = crypto.sha256.convert(plaintext).toString();
    final proof = await proofProvider.signCloudRequest(
      nonce: nonce,
      ts: timestamp,
      digestHex: digestHex,
      pkg: pkg,
    );
    _require(proof.isNotEmpty, 'x-client-proof 为空');
    final parts = CloudAesGcm.encryptJsonParts(
      key: session.keys.clientToServer,
      plaintext: plaintext,
      aad: utf8.encode(proof),
      iv: iv,
    );
    return CloudEncryptedRequestPlan(
      method: normalizedMethod,
      uri: uri,
      headers: {
        'content-type': 'application/json; charset=utf-8',
        'x-enc-session': session.sessionId,
        'x-enc-ts': timestamp,
        'x-enc-nonce': nonce,
        'x-client-pkg': pkg,
        'x-client-platform': platform,
        if (appVersionCode != null && appVersionCode!.isNotEmpty)
          'x-app-version-code': appVersionCode!,
        'x-client-proof': proof,
        if (deviceSn != null && deviceSn!.isNotEmpty) 'x-device-sn': deviceSn!,
        if (cloudToken != null && cloudToken!.isNotEmpty)
          'x-cloud-token': cloudToken!,
      },
      body: parts,
    );
  }
}

class CloudDecryptedResponse {
  final Uint8List plaintext;
  final int? envelopeTimestampSeconds;

  const CloudDecryptedResponse(this.plaintext, this.envelopeTimestampSeconds);

  Map<String, Object?> json() {
    try {
      final decoded = jsonDecode(utf8.decode(plaintext));
      _require(decoded is Map<String, Object?>, '解密响应不是 JSON 对象');
      return decoded;
    } on FormatException {
      _fail('解密响应不是有效 UTF-8 JSON');
    }
  }
}

class CloudEnvelopeDecoder {
  const CloudEnvelopeDecoder._();

  static CloudDecryptedResponse decrypt({
    required CloudHandshakeSession session,
    required String proof,
    required List<int> responseBytes,
    Map<String, String> headers = const {},
    DateTime? now,
  }) {
    _require(proof.isNotEmpty, '解密必须提供对应的 x-client-proof');
    final timestampSeconds = int.tryParse(headers['x-enc-ts'] ?? '');
    if (timestampSeconds != null) {
      final localAdjusted =
          (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
      _require(
        (localAdjusted - timestampSeconds).abs() <= 5,
        '加密响应时间戳已过期或时钟不匹配',
      );
    }
    final utf8Response = utf8.decode(responseBytes, allowMalformed: true);
    if (utf8Response.trimLeft().startsWith('{')) {
      try {
        final map = jsonDecode(utf8Response);
        _require(map is Map<String, Object?>, '加密响应不是 JSON 对象');
        final ivText = map['iv'];
        final cipherText = map['cipher'];
        _require(
          ivText is String && cipherText is String,
          '加密响应缺少 iv 或 cipher',
        );
        final plaintext = CloudAesGcm.decrypt(
          key: session.keys.serverToClient,
          iv: base64Decode(ivText),
          ciphertextWithTag: base64Decode(cipherText),
          aad: utf8.encode(proof),
        );
        return CloudDecryptedResponse(plaintext, timestampSeconds);
      } on FormatException {
        // 普通 JSON 解析失败后，仍可能是二进制紧凑响应。
      }
    }
    final plaintext = CloudAesGcm.decryptCompactBytes(
      key: session.keys.serverToClient,
      compactBytes: responseBytes,
      aad: utf8.encode(proof),
    );
    return CloudDecryptedResponse(plaintext, timestampSeconds);
  }
}

String _requireNonce(List<int> nonceBytes) {
  _require(nonceBytes.length == 16, 'nonce 必须为 16 字节');
  return _hex(nonceBytes);
}

Uint8List _decodeBase64(String value, String field) {
  try {
    return base64Decode(value);
  } on FormatException {
    _fail('$field 不是有效 Base64');
  }
}

Uint8List _fixedBytes(BigInt value, int length) {
  final hex = value.toRadixString(16).padLeft(length * 2, '0');
  _require(hex.length == length * 2, 'P-256 坐标超出 32 字节');
  return Uint8List.fromList([
    for (var i = 0; i < hex.length; i += 2)
      int.parse(hex.substring(i, i + 2), radix: 16),
  ]);
}

BigInt _bigInt(List<int> bytes) {
  var result = BigInt.zero;
  for (final byte in bytes) {
    result = (result << 8) | BigInt.from(byte);
  }
  return result;
}

void _zero(List<int> bytes) {
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = 0;
  }
}

void _validateKey(List<int> key) {
  _require(key.length == 32, 'CloudEnvelope 必须使用 AES-256 密钥');
}
