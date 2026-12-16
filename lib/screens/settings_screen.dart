import 'package:flutter/material.dart';

import '../screens/diagnostics_screen.dart';
import '../services/debug_controller.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.debug});

  final DebugController? debug;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _dark = true;
  bool _notification = true;
  bool _background = true;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
        children: [
          const Text('我的',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      image: const DecorationImage(
                          image: AssetImage('assets/images/app_icon.png'),
                          fit: BoxFit.cover))),
              const SizedBox(width: 14),
              const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Evan',
                        style: TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w700)),
                    SizedBox(height: 4),
                    Text('博越 L 车主 · 演示账号',
                        style: TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary)),
                  ]),
              const Spacer(),
              const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
            ]),
          ),
          const SizedBox(height: 24),
          const SectionTitle('偏好设置'),
          _switch(Icons.dark_mode_outlined, '深色模式', '跟随应用主题显示', _dark,
              (v) => setState(() => _dark = v)),
          _switch(Icons.notifications_none_rounded, '车辆通知', '接收车辆状态变化提醒',
              _notification, (v) => setState(() => _notification = v)),
          _switch(Icons.memory_rounded, '后台保活', '保持车控与蓝牙服务运行', _background,
              (v) => setState(() => _background = v)),
          const SizedBox(height: 24),
          const SectionTitle('车辆与协议'),
          _link(Icons.directions_car_outlined, '我的车辆', '博越 L'),
          _link(Icons.key_outlined, '数字钥匙管理', '1 把钥匙'),
          _link(Icons.api_outlined, '车控协议', '演示适配器'),
          _link(Icons.bug_report_outlined, '诊断日志', '抓包与日志',
              onTap: widget.debug == null
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              DiagnosticsScreen(controller: widget.debug!),
                        ),
                      )),
          const SizedBox(height: 24),
          const SectionTitle('关于'),
          _link(Icons.info_outline, 'HeiHei的博越L助手', '版本 2.0.71'),
          _link(Icons.privacy_tip_outlined, '隐私与安全', '本地演示，不收集账号'),
        ],
      );

  Widget _switch(IconData icon, String title, String subtitle, bool value,
          ValueChanged<bool> onChanged) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: SwitchListTile(
          tileColor: AppTheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentPadding: const EdgeInsets.fromLTRB(16, 2, 10, 2),
          secondary: Icon(icon, color: AppTheme.textSecondary, size: 22),
          title: Text(title,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          subtitle: Text(subtitle,
              style:
                  const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
          value: value,
          onChanged: onChanged,
        ),
      );

  Widget _link(IconData icon, String title, String value,
          {VoidCallback? onTap}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          tileColor: AppTheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          contentPadding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
          leading: Icon(icon, color: AppTheme.textSecondary, size: 22),
          title: Text(title, style: const TextStyle(fontSize: 14)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(value,
                style: const TextStyle(
                    fontSize: 12, color: AppTheme.textSecondary)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right,
                size: 18, color: AppTheme.textSecondary),
          ]),
          onTap: onTap ??
              () => ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('$title 功能待接入'))),
        ),
      );
}
