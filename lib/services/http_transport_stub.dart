/// Web 平台的占位实现：不发起任何真实请求。
library;

Future<Map<String, Object?>> httpSendJson({
  required Uri uri,
  required String method,
  required Map<String, String> headers,
  required String body,
  required Duration timeout,
  bool acceptAnyCertificate = false,
}) async {
  throw UnsupportedError('Web 构建不提供真实 HTTP 调试传输层');
}

Future<Map<String, Object?>> httpSendRawBytes({
  required Uri uri,
  required String method,
  required Map<String, String> headers,
  required String body,
  required Duration timeout,
  bool acceptAnyCertificate = false,
}) async {
  throw UnsupportedError('Web 构建不提供真实 HTTP 调试传输层');
}
