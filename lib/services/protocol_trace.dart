/// 协议调试日志。
///
/// 仅记录本应用自己发起的请求计划、签名头、响应与错误；不读取其他 App 的
/// 网络数据。所有敏感字段（令牌、proof、签名、密码、验证码、VIN 等）在写入
/// 前都会被脱敏。日志默认只存在于内存中，可手动导出为文本。
library;

import 'package:flutter/foundation.dart';

import 'geely_protocol.dart'
    show GeelyRequestPlan, GeelyResponse, GeelyTransport;

enum TraceDirection { plan, request, response, plaintext, error }

class ProtocolTraceEntry {
  final DateTime at;
  final TraceDirection direction;
  final String label;
  final Map<String, String> headers;
  final Object? body;
  final String? note;

  const ProtocolTraceEntry({
    required this.at,
    required this.direction,
    required this.label,
    this.headers = const {},
    this.body,
    this.note,
  });

  Map<String, Object?> toJson() => {
        'at': at.toIso8601String(),
        'direction': direction.name,
        'label': label,
        'headers': headers,
        if (body != null) 'body': body,
        if (note != null) 'note': note,
      };
}

/// 脱敏工具。打码规则独立于存储层，便于单元测试。
class TraceRedactor {
  const TraceRedactor();

  static const _maskedHeaderKeys = <String>[
    'authorization',
    'cookie',
    'set-cookie',
    'x-client-proof',
    'x-signature',
    'x-ca-signature',
    'cloudtoken',
    'usptoken',
    'v1token',
    'accesstoken',
    'refreshtoken',
    'x-cloud-token',
  ];

  static const _maskedBodyKeys = <String>[
    'phone',
    'mobile',
    'vin',
    'password',
    'code',
    'smscode',
    'cloudtoken',
    'accesstoken',
    'refreshtoken',
    'usptoken',
    'v1token',
    'txcookie',
    'riskcertifyid',
    'certifyid',
    'proof',
    'cipher',
    'iv',
    'clientpub',
    'serverpub',
  ];

  Map<String, String> headers(Map<String, String> source) => source.map(
        (key, value) => MapEntry(key, _maskHeader(key, value)),
      );

  Object? body(Object? source) {
    if (source is Map) {
      return source.map((key, value) {
        final name = key.toString();
        if (_shouldMaskBody(name)) {
          return MapEntry(name, _mask(name, value));
        }
        return MapEntry(name, body(value));
      });
    }
    if (source is List) {
      return source.map(body).toList(growable: false);
    }
    return source;
  }

  bool _shouldMaskBody(String key) =>
      _maskedBodyKeys.contains(key.toLowerCase().replaceAll('_', ''));

  String _maskHeader(String key, String value) {
    final normalized = key.toLowerCase().replaceAll('_', '');
    if (_maskedHeaderKeys.any(normalized.contains)) {
      return _mask(key, value)!.toString();
    }
    return value;
  }

  Object? _mask(String key, Object? value) {
    if (value == null) return null;
    final text = value.toString();
    if (text.isEmpty) return '';
    if (key.toLowerCase() == 'phone' || key.toLowerCase() == 'mobile') {
      return text.length >= 7
          ? '${text.substring(0, 3)}****${text.substring(text.length - 4)}'
          : '***';
    }
    if (text.length <= 8) return '***';
    return '${text.substring(0, 4)}…${text.substring(text.length - 2)}'
        '(len=${text.length})';
  }
}

/// 内存日志。写满 [limit] 条后丢弃最早记录，避免长期占用内存。
class ProtocolTrace extends ChangeNotifier {
  ProtocolTrace({this.limit = 200, TraceRedactor? redactor})
      : _redactor = redactor ?? const TraceRedactor();

  final int limit;
  final TraceRedactor _redactor;
  final List<ProtocolTraceEntry> _entries = [];

  List<ProtocolTraceEntry> get entries => List.unmodifiable(_entries);
  bool get isEmpty => _entries.isEmpty;

  void addPlan({
    required String label,
    required GeelyRequestPlan plan,
    Map<String, String> signedHeaders = const {},
    String? note,
  }) {
    _add(ProtocolTraceEntry(
      at: DateTime.now(),
      direction: TraceDirection.plan,
      label: label,
      headers: _redactor.headers(signedHeaders),
      body: _redactor.body(plan.body),
      note: note ?? '仅请求计划，未发送',
    ));
  }

  void addRequest({
    required String label,
    required Map<String, String> headers,
    Object? body,
  }) {
    _add(ProtocolTraceEntry(
      at: DateTime.now(),
      direction: TraceDirection.request,
      label: label,
      headers: _redactor.headers(headers),
      body: _redactor.body(body),
    ));
  }

  void addResponse({
    required String label,
    required GeelyResponse response,
  }) {
    _add(ProtocolTraceEntry(
      at: DateTime.now(),
      direction: TraceDirection.response,
      label: label,
      body: _redactor.body(response.json),
      note: 'HTTP ${response.statusCode}',
    ));
  }

  /// 记录明文业务数据（加密前的请求体 / 解密后的响应）。
  ///
  /// 仍经过 [TraceRedactor] 脱敏令牌、手机号、验证码等敏感字段，
  /// 但保留车况等业务字段，便于真机核对恢复的字段结构。
  void addPlaintext({
    required String label,
    required Object? data,
    String? note,
  }) {
    _add(ProtocolTraceEntry(
      at: DateTime.now(),
      direction: TraceDirection.plaintext,
      label: label,
      body: _redactor.body(data),
      note: note,
    ));
  }

  void addError({required String label, required Object error}) {
    _add(ProtocolTraceEntry(
      at: DateTime.now(),
      direction: TraceDirection.error,
      label: label,
      note: error.toString(),
    ));
  }

  void clear() {
    _entries.clear();
    notifyListeners();
  }

  void _add(ProtocolTraceEntry entry) {
    _entries.add(entry);
    if (_entries.length > limit) {
      _entries.removeRange(0, _entries.length - limit);
    }
    notifyListeners();
  }

  String exportText() {
    final buffer = StringBuffer()
      ..writeln('# HeiHei 协议调试日志')
      ..writeln('# 导出时间: ${DateTime.now().toIso8601String()}')
      ..writeln('# 敏感字段已脱敏；plan 表示未发送的请求计划')
      ..writeln();
    for (final entry in _entries) {
      buffer
        ..writeln('[${entry.at.toIso8601String()}] '
            '${entry.direction.name.toUpperCase()} ${entry.label}')
        ..writeln('headers:');
      entry.headers.forEach((key, value) => buffer.writeln('  $key: $value'));
      if (entry.body != null) buffer.writeln('body: ${entry.body}');
      if (entry.note != null) buffer.writeln('note: ${entry.note}');
      buffer.writeln();
    }
    return buffer.toString();
  }
}

/// 包装任意传输层，自动记录请求、响应和错误。
class TracingTransport implements GeelyTransport {
  const TracingTransport({
    required this.inner,
    required this.trace,
  });

  final GeelyTransport inner;
  final ProtocolTrace trace;

  @override
  Future<GeelyResponse> send(
    GeelyRequestPlan request,
    Map<String, String> headers,
  ) async {
    final label = '${request.method} ${request.uri.path}';
    trace.addRequest(
      label: label,
      headers: headers,
      body: request.body,
    );
    try {
      final response = await inner.send(request, headers);
      trace.addResponse(label: label, response: response);
      return response;
    } catch (error) {
      trace.addError(label: label, error: error);
      rethrow;
    }
  }
}
