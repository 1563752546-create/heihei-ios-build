/// 诊断用签名器：把从旧 IPA AOT 恢复的 CA/TSP 配置和 proof 应用到请求计划。
///
/// 仅用于生成可供检查/导出的真实签名头。签名规则虽已通过独立向量测试，
/// 但尚未对真实服务器验证；本类不会自行发送任何请求。
library;

import 'dart:math';

import 'cloud_envelope.dart' show GeelyProofProvider;
import 'geely_protocol.dart';
import 'geely_upstream_config.dart';

enum RecoveredProfile { ucCa, tocCa, sncTsp }

class RecoveredRequestSigner implements GeelyRequestSigner {
  RecoveredRequestSigner({
    this.profile = RecoveredProfile.ucCa,
    this.userId = '',
    this.proofProvider,
    Random? random,
  }) : _random = random ?? Random.secure();

  final RecoveredProfile profile;
  final String userId;
  final GeelyProofProvider? proofProvider;
  final Random _random;

  final _uc = const GeelyUcCaConfig();
  final _toc = const GeelyTocCaConfig();
  final _snc = const GeelySncTspConfig();

  String _nonce([int length = 16]) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(
      length,
      (_) => chars[_random.nextInt(chars.length)],
    ).join();
  }

  @override
  Future<Map<String, String>> sign(GeelyRequestPlan request) async {
    final url = request.uri.toString();
    final method = request.method;
    switch (profile) {
      case RecoveredProfile.ucCa:
        return _uc.sign(
          method: method,
          url: url,
          headers: request.unsignedHeaders,
          nonce: _nonce(),
          timestamp: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: userId,
        );
      case RecoveredProfile.tocCa:
        return _toc.sign(
          method: method,
          url: url,
          headers: request.unsignedHeaders,
          nonce: _nonce(),
          timestamp: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: userId,
        );
      case RecoveredProfile.sncTsp:
        final headers = _snc.sign(
          method: method,
          url: url,
          headers: request.unsignedHeaders,
          nonce: _nonce(),
        );
        final provider = proofProvider;
        if (provider != null) {
          final nonce = _nonce(32);
          final ts = DateTime.now().millisecondsSinceEpoch.toString();
          headers['x-client-nonce'] = nonce;
          headers['x-client-ts'] = ts;
          headers['x-client-proof'] = await provider.signCloudRequest(
            nonce: nonce,
            ts: ts,
            digestHex: '',
            pkg: 'com.heihei.car',
          );
        }
        return headers;
    }
  }
}
