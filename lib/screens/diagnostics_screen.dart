import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/debug_controller.dart';
import '../services/geely_protocol.dart';
import '../services/protocol_trace.dart';
import '../services/recovered_signer.dart';
import '../theme.dart';
import '../widgets/common.dart';

class DiagnosticsScreen extends StatefulWidget {
  const DiagnosticsScreen({super.key, required this.controller});

  final DebugController controller;

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  final _phone = TextEditingController(text: '13800000000');
  final _code = TextEditingController(text: '123456');
  final _vin = TextEditingController(text: 'LFV4A24F9P0000001');
  final _deviceSn = TextEditingController(text: 'heihei-debug-device');
  final _accessCode = TextEditingController();

  DebugController get c => widget.controller;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    _vin.dispose();
    _deviceSn.dispose();
    _accessCode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (context, _) => Scaffold(
          backgroundColor: AppTheme.background,
          appBar: AppBar(
            title: const Text('诊断日志'),
            actions: [
              IconButton(
                tooltip: '复制全部日志',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: c.trace.isEmpty ? null : _copy,
              ),
              IconButton(
                tooltip: '清空日志',
                icon: const Icon(Icons.delete_outline),
                onPressed: c.trace.isEmpty ? null : c.clear,
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
            children: [
              _banner(),
              const SizedBox(height: 20),
              const SectionTitle('输入参数'),
              _field('手机号', _phone),
              _field('短信验证码 / 密码', _code, obscure: true),
              _field('VIN', _vin),
              _field('设备 SN（deviceSn）', _deviceSn),
              _field('accessCode（可选，握手用）', _accessCode),
              const SizedBox(height: 8),
              const SectionTitle('签名配置'),
              _profileSelector(),
              const SizedBox(height: 8),
              const SectionTitle('生成请求（不发送）'),
              _action(Icons.sms_outlined, '短信登录', () async {
                final plan = GeelyCloudClient().planSmsLogin(
                  phone: _phone.text.trim(),
                  smsCode: _code.text.trim(),
                  device: {'os': 'ios', 'model': 'debug'},
                );
                await c.previewSigned(plan, label: 'POST /v1/auth/login/sms');
              }),
              _action(Icons.directions_car_outlined, '车辆列表', () async {
                await c.previewSigned(
                  GeelyCloudClient().planVehicles(),
                  label: 'POST /v1/vehicles/list',
                );
              }),
              _action(Icons.monitor_heart_outlined, '实时车况', () async {
                final plan =
                    GeelyCloudClient().planLiveState(vin: _vin.text.trim());
                await c.previewSigned(plan, label: 'POST /v1/vehicles/live');
              }),
              _action(Icons.lock_outlined, '车控计划（仅预览）', () async {
                final plan = GeelyCloudClient().planControlSend(action: 'lock');
                c.previewPlan(plan, label: '车控计划 · 禁止发送');
              }),
              const SizedBox(height: 8),
              const SectionTitle('真实网络（诊断）'),
              SwitchListTile(
                tileColor: AppTheme.surface,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                secondary: const Icon(Icons.wifi_outlined,
                    color: AppTheme.textSecondary),
                title: const Text('启用真实网络请求', style: TextStyle(fontSize: 14)),
                subtitle: const Text('仅允许登录与只读查询；车控路径始终被拦截',
                    style:
                        TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                value: c.realNetwork,
                onChanged: (v) => c.setRealNetwork(v),
              ),
              _action(Icons.cloud_upload_outlined, '发送短信登录（真实网络）', () async {
                final plan = GeelyCloudClient().planSmsLogin(
                  phone: _phone.text.trim(),
                  smsCode: _code.text.trim(),
                  device: {'os': 'ios', 'model': 'debug'},
                );
                await c.sendReadOnly(plan, label: 'POST /v1/auth/login/sms');
              }, danger: true),
              _action(Icons.list_alt_outlined, '拉取车辆列表（真实网络）', () async {
                await c.sendReadOnly(
                  GeelyCloudClient().planVehicles(),
                  label: 'POST /v1/vehicles/list',
                );
              }, danger: true),
              const SizedBox(height: 20),
              const SectionTitle('CloudEnvelope 内置探针'),
              _probeStatus(),
              _action(Icons.handshake_outlined, '① 运行握手（派生会话密钥）', () async {
                c.setDeviceSn(_deviceSn.text.trim());
                final code = _accessCode.text.trim();
                await c.runHandshake(accessCode: code.isEmpty ? null : code);
              }, danger: true),
              _action(Icons.lock_open_outlined, '② 加密请求 · 车辆列表', () async {
                await c.sendEncrypted('/v1/vehicles/list', const {});
              }, danger: true),
              _action(Icons.monitor_heart_outlined, '② 加密请求 · 实时车况', () async {
                await c.sendEncrypted('/v1/vehicles/live', {
                  'vin': _vin.text.trim(),
                });
              }, danger: true),
              if (c.lastProbe != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '探针结果: ${c.lastProbe}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (c.lastError != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('错误: ${c.lastError}',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFFFFC2C9))),
                ),
              ],
              const SizedBox(height: 20),
              SectionTitle('请求记录 (${c.trace.entries.length})',
                  action: '导出', onAction: c.trace.isEmpty ? null : _copy),
              if (c.trace.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Text('暂无记录，点击上方按钮生成请求',
                        style: TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary)),
                  ),
                )
              else
                ...c.trace.entries.reversed.map(_entryTile),
            ],
          ),
        ),
      );

  Widget _banner() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.accent.withValues(alpha: .25)),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.shield_outlined, color: AppTheme.accent, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                '敏感值已自动脱敏（令牌、proof、签名、密码、VIN 等）。'
                '内置探针在 App 内解密，明文请求/响应会记入日志；'
                '真实网络开关默认关闭，车控路径始终被拦截。',
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
            ),
          ],
        ),
      );

  Widget _field(String label, TextEditingController ctrl,
          {bool obscure = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: ctrl,
          obscureText: obscure,
          style: const TextStyle(fontSize: 14, color: AppTheme.textPrimary),
          decoration: InputDecoration(
            labelText: label,
            labelStyle:
                const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            filled: true,
            fillColor: AppTheme.surface,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      );

  Widget _probeStatus() => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(
            c.hasSession ? Icons.check_circle_outline : Icons.radio_button_unchecked,
            size: 18,
            color: c.hasSession ? Colors.tealAccent : AppTheme.textSecondary,
          ),
          const SizedBox(width: 8),
          Text(
            c.hasSession ? '会话已建立（可发加密请求）' : '尚未握手（先运行①）',
            style: TextStyle(
                fontSize: 12,
                color: c.hasSession ? Colors.tealAccent : AppTheme.textSecondary),
          ),
        ]),
      );

  Widget _profileSelector() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: DropdownButton<RecoveredProfile>(
          value: c.currentProfile,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          dropdownColor: AppTheme.surfaceHigh,
          items: const [
            DropdownMenuItem(
                value: RecoveredProfile.ucCa, child: Text('UC CA · 用户/登录')),
            DropdownMenuItem(
                value: RecoveredProfile.tocCa, child: Text('TOC CA · 网关')),
            DropdownMenuItem(
                value: RecoveredProfile.sncTsp, child: Text('SNC TSP · 车控域')),
          ],
          onChanged: (v) {
            if (v != null) c.setProfile(v);
          },
        ),
      );

  Widget _action(IconData icon, String label, Future<void> Function() onTap,
          {bool danger = false}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          tileColor: AppTheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          leading: Icon(icon, color: AppTheme.textSecondary, size: 20),
          title: Text(label, style: const TextStyle(fontSize: 14)),
          trailing: Icon(Icons.chevron_right,
              size: 18,
              color: danger ? AppTheme.accent : AppTheme.textSecondary),
          onTap: onTap,
        ),
      );

  Widget _entryTile(ProtocolTraceEntry entry) {
    final color = switch (entry.direction) {
      TraceDirection.plan => AppTheme.textSecondary,
      TraceDirection.request => AppTheme.accent,
      TraceDirection.response => Colors.tealAccent,
      TraceDirection.plaintext => const Color(0xFF8CE0C0),
      TraceDirection.error => AppTheme.accent,
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.circle, size: 8, color: color),
            const SizedBox(width: 8),
            Text(entry.direction.name.toUpperCase(),
                style: TextStyle(fontSize: 11, color: color)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(entry.label,
                  style: const TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            entry.headers.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
            style: const TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: AppTheme.textSecondary),
          ),
          if (entry.body != null) ...[
            const SizedBox(height: 6),
            Text('body: ${entry.body}',
                style: const TextStyle(
                    fontSize: 11,
                    fontFamily: 'monospace',
                    color: AppTheme.textSecondary)),
          ],
          if (entry.note != null) ...[
            const SizedBox(height: 6),
            Text(entry.note!, style: TextStyle(fontSize: 11, color: color)),
          ],
        ],
      ),
    );
  }

  void _copy() {
    Clipboard.setData(ClipboardData(text: c.trace.exportText()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('日志已复制到剪贴板')),
    );
  }
}
