import 'package:flutter/material.dart';

import '../models/vehicle.dart';
import '../services/vehicle_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

typedef ControlAction = Future<void> Function(Future<ControlResult> Function());

class HomeScreen extends StatelessWidget {
  final VehicleService service;
  VehicleState get state => service.state;
  final bool busy;
  final ControlAction run;
  const HomeScreen(
      {required this.service,
      required this.busy,
      required this.run,
      super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  image: const DecorationImage(
                      image: AssetImage('assets/images/app_icon.png'),
                      fit: BoxFit.cover)),
            ),
            const SizedBox(width: 12),
            const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('HeiHei的博越L助手',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  SizedBox(height: 2),
                  Text('早上好，Evan',
                      style: TextStyle(
                          fontSize: 12, color: AppTheme.textSecondary)),
                ]),
            const Spacer(),
            IconButton(
                onPressed: () {},
                icon: const Icon(Icons.notifications_none_rounded),
                tooltip: '消息'),
          ],
        ),
        const SizedBox(height: 18),
        const DemoBanner(),
        _vehicleCard(context),
        const SizedBox(height: 22),
        const SectionTitle('快捷控制'),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: .82,
          children: [
            ControlTile(
                icon: state.locked
                    ? Icons.lock_outline
                    : Icons.lock_open_outlined,
                label: state.locked ? '已上锁' : '已解锁',
                active: !state.locked,
                onTap: busy
                    ? null
                    : () => run(() => service.setLocked(!state.locked))),
            ControlTile(
                icon: Icons.power_settings_new_rounded,
                label: state.engineOn ? '熄火' : '启动',
                active: state.engineOn,
                onTap: busy
                    ? null
                    : () => run(() => service.setEngine(!state.engineOn))),
            ControlTile(
                icon: Icons.ac_unit_rounded,
                label: state.acOn ? '空调开' : '空调关',
                active: state.acOn,
                onTap:
                    busy ? null : () => run(() => service.setAc(!state.acOn))),
            ControlTile(
                icon: Icons.local_fire_department_outlined,
                label: '前挡除霜',
                active: state.defrost,
                onTap: busy
                    ? null
                    : () => run(() => service.setDefrost(!state.defrost))),
            ControlTile(
                icon: Icons.airline_seat_recline_extra_rounded,
                label: '座椅加热',
                active: state.seatHeating,
                onTap: busy
                    ? null
                    : () =>
                        run(() => service.setSeatHeating(!state.seatHeating))),
            ControlTile(
                icon: Icons.airline_seat_recline_extra_outlined,
                label: '座椅通风',
                active: state.seatVentilation,
                onTap: busy
                    ? null
                    : () => run(() =>
                        service.setSeatVentilation(!state.seatVentilation))),
            ControlTile(
                icon: Icons.door_sliding_outlined,
                label: state.trunkOpen ? '尾门开' : '尾门关',
                active: state.trunkOpen,
                onTap: busy
                    ? null
                    : () => run(() => service.setTrunk(!state.trunkOpen))),
            ControlTile(
                icon: Icons.my_location_rounded,
                label: '寻车',
                onTap: busy ? null : () => run(() => service.findVehicle())),
            ControlTile(
                icon: Icons.campaign_outlined,
                label: '闪灯鸣笛',
                onTap: busy ? null : () => run(() => service.flashAndHonk())),
            ControlTile(
                icon: Icons.logout_rounded,
                label: '离车闭锁',
                active: state.walkAwayLock,
                onTap: busy
                    ? null
                    : () =>
                        run(() => service.setWalkAwayLock(!state.walkAwayLock))),
            ControlTile(
                icon: Icons.login_rounded,
                label: '靠近解锁',
                active: state.approachUnlock,
                onTap: busy
                    ? null
                    : () => run(() =>
                        service.setApproachUnlock(!state.approachUnlock))),
            ControlTile(
                icon: Icons.sensor_window_outlined,
                label: '车窗',
                onTap: () => _showComingSoon(context, '车窗控制')),
          ],
        ),
        const SizedBox(height: 22),
        const SectionTitle('车内温度'),
        _climateCard(context),
        const SizedBox(height: 22),
        const SectionTitle('车辆状态'),
        _statusCard(),
      ],
    );
  }

  Widget _vehicleCard(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [const Color(0xFF24262F), AppTheme.surface]),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: .06)),
        ),
        child: Column(
          children: [
            Row(children: [
              const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('博越 L',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w700)),
                    SizedBox(height: 4),
                    Text('吉利汽车 · 已绑定',
                        style: TextStyle(
                            fontSize: 12, color: AppTheme.textSecondary)),
                  ]),
              const Spacer(),
              StatusPill(
                  icon: Icons.circle,
                  text: state.locked ? '已锁车' : '未锁车',
                  color:
                      state.locked ? const Color(0xFF63DDA4) : AppTheme.accent),
            ]),
            const SizedBox(height: 4),
            Image.asset('assets/images/boyou_l.webp',
                height: 180, fit: BoxFit.contain),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _metric('${state.rangeKm}', 'km 续航', Icons.route_outlined),
              _metric('${state.fuelPercent}%', '燃油',
                  Icons.local_gas_station_outlined),
              _metric('${state.odometerKm}', 'km 里程', Icons.speed_outlined),
            ]),
            const SizedBox(height: 12),
            Text('${state.parkedAt} · ${state.updatedAt}',
                style: const TextStyle(
                    fontSize: 11, color: AppTheme.textSecondary)),
          ],
        ),
      );

  Widget _metric(String value, String label, IconData icon) =>
      Column(children: [
        Row(children: [
          Icon(icon, size: 14, color: AppTheme.textSecondary),
          const SizedBox(width: 4),
          Text(value,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))
        ]),
        const SizedBox(height: 3),
        Text(label,
            style:
                const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
      ]);

  Widget _climateCard(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
            color: AppTheme.surface, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          Row(children: [
            const Icon(Icons.thermostat_outlined, color: AppTheme.accent),
            const SizedBox(width: 8),
            Text(state.acOn ? '空调运行中' : '空调已关闭',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const Spacer(),
            Switch(
                value: state.acOn,
                onChanged: busy ? null : (v) => run(() => service.setAc(v))),
          ]),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton.filledTonal(
                onPressed: busy
                    ? null
                    : () => run(
                        () => service.setTemperature(state.temperature - .5)),
                icon: const Icon(Icons.remove)),
            SizedBox(
                width: 28,
                child: Text('${state.temperature.toStringAsFixed(1)}°',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 34, fontWeight: FontWeight.w300))),
            IconButton.filledTonal(
                onPressed: busy
                    ? null
                    : () => run(
                        () => service.setTemperature(state.temperature + .5)),
                icon: const Icon(Icons.add)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            const Text('风量',
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            const SizedBox(width: 12),
            Expanded(
                child: Slider(
                    value: state.fanLevel.toDouble(),
                    min: 1,
                    max: 5,
                    divisions: 4,
                    label: '${state.fanLevel} 档',
                    onChanged: busy
                        ? null
                        : (v) => run(() => service.setFanLevel(v.round())))),
            Text('${state.fanLevel} 档', style: const TextStyle(fontSize: 12)),
          ]),
        ]),
      );

  Widget _statusCard() => Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
            color: AppTheme.surface, borderRadius: BorderRadius.circular(20)),
        child: Column(children: const [
          _StatusRow(Icons.lock_outline, '车门 / 车窗', '全部关闭'),
          Divider(indent: 52, height: 1),
          _StatusRow(Icons.tire_repair_outlined, '胎压', '正常 · 2.5 bar'),
          Divider(indent: 52, height: 1),
          _StatusRow(Icons.build_outlined, '保养', '距下次保养 3,260 km'),
        ]),
      );

  void _showComingSoon(BuildContext context, String feature) =>
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppTheme.surface,
        showDragHandle: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.architecture_outlined,
                size: 36, color: AppTheme.accent),
            const SizedBox(height: 12),
            Text(feature,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('锦绣版支持此功能，等待接入真实车控协议。',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary)),
          ]),
        ),
      );
}

class _StatusRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatusRow(this.icon, this.label, this.value);
  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, size: 21, color: AppTheme.textSecondary),
        title: Text(label, style: const TextStyle(fontSize: 14)),
        trailing: Text(value,
            style:
                const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
      );
}
