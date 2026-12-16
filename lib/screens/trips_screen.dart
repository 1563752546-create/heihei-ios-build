import 'package:flutter/material.dart';

import '../services/vehicle_service.dart';
import '../theme.dart';
import '../widgets/common.dart';

class TripsScreen extends StatelessWidget {
  const TripsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final trips = MockTripService.trips;
    final distance = trips.fold<double>(0, (sum, t) => sum + t.distance);
    final energy = trips.fold<double>(0, (sum, t) => sum + t.energy);
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        const Text('行程与能耗',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        const Text('每一次出行，都心中有数',
            style: TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF222B28), AppTheme.surface]),
              borderRadius: BorderRadius.circular(24)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('本月总里程',
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
            const SizedBox(height: 8),
            Text(distance.toStringAsFixed(1),
                style:
                    const TextStyle(fontSize: 38, fontWeight: FontWeight.w300)),
            const Text('km', style: TextStyle(color: AppTheme.textSecondary)),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(child: _metric('${energy.toStringAsFixed(1)} L', '总能耗')),
              Expanded(
                  child: _metric(
                      '${(energy / distance * 100).toStringAsFixed(1)} L',
                      '百公里能耗')),
              Expanded(child: _metric('${trips.length} 次', '出行次数')),
            ]),
          ]),
        ),
        const SizedBox(height: 24),
        const SectionTitle('最近行程'),
        ...trips.map((trip) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                        color: AppTheme.accentSoft,
                        borderRadius: BorderRadius.circular(13)),
                    child: const Icon(Icons.route_outlined,
                        color: AppTheme.accent, size: 21)),
                const SizedBox(width: 14),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(trip.title,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 5),
                      Text('12月${trip.date.split('/')[1]}日 · ${trip.duration}',
                          style: const TextStyle(
                              fontSize: 11, color: AppTheme.textSecondary)),
                    ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${trip.distance.toStringAsFixed(1)} km',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 5),
                  Text('${trip.energy.toStringAsFixed(1)} L',
                      style: const TextStyle(
                          fontSize: 11, color: AppTheme.textSecondary)),
                ]),
              ]),
            )),
      ],
    );
  }

  Widget _metric(String value, String label) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(label,
            style:
                const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
      ]);
}
