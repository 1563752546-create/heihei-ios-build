import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'geely_protocol.dart';

/// 旧 IPA `LocalSigner.encryptVehicleIdentifier` 使用的车辆标识加密。
///
/// 已确认算法为 AES-128-CBC + PKCS7 + Base64，默认 key/IV 均为 16 字节
/// ASCII。调用方应传入 VIN；本类不读取配置、不发送请求。
class GeelyVehicleIdentifierCipher {
  final Uint8List key;
  final Uint8List iv;

  GeelyVehicleIdentifierCipher({
    String key = '2cd8bafdd1c4789a',
    String iv = '765a61ce8a29a2e1',
  })  : key = _validateSecret(key, 'key'),
        iv = _validateSecret(iv, 'iv');

  static const defaultKey = '2cd8bafdd1c4789a';
  static const defaultIv = '765a61ce8a29a2e1';

  String encrypt(String value) {
    final plaintext = value.trim();
    if (plaintext.isEmpty) {
      throw const GeelyProtocolException('车辆标识不能为空');
    }
    final cipher =
        PaddedBlockCipherImpl(PKCS7Padding(), CBCBlockCipher(AESEngine()))
          ..init(
            true,
            PaddedBlockCipherParameters(
              ParametersWithIV(KeyParameter(_copy(key)), _copy(iv)),
              null,
            ),
          );
    return base64Encode(cipher.process(utf8.encode(plaintext)));
  }

  String decrypt(String encoded) {
    final cipher =
        PaddedBlockCipherImpl(PKCS7Padding(), CBCBlockCipher(AESEngine()))
          ..init(
            false,
            PaddedBlockCipherParameters(
              ParametersWithIV(KeyParameter(_copy(key)), _copy(iv)),
              null,
            ),
          );
    try {
      return utf8.decode(cipher.process(base64Decode(encoded)));
    } on FormatException {
      throw const GeelyProtocolException('车辆标识不是有效 Base64');
    } on InvalidCipherTextException {
      throw const GeelyProtocolException('车辆标识解密失败');
    }
  }

  static Uint8List _validateSecret(String value, String name) {
    final bytes = utf8.encode(value);
    if (bytes.length != 16) {
      throw ArgumentError.value(value, name, '必须是 16 字节 ASCII');
    }
    return bytes;
  }

  static Uint8List _copy(Uint8List value) => Uint8List.fromList(value);
}
