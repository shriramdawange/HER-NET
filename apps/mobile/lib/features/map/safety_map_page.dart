import 'package:flutter/material.dart';

import '../../core/app_theme.dart';
import '../home/current_location_map.dart';
import '../stations/stations_page.dart';

class SafetyMapPage extends StatelessWidget {
  const SafetyMapPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Safety map')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Text('Your location, at a glance', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 5),
        const Text(
          'View your device location and open the verified police-station directory. Nearby responder details are shown only through authorized safety workflows.',
          style: TextStyle(color: AppTheme.muted, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 16),
        const CurrentLocationMap(height: 420),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.paleBlue,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline_rounded, color: AppTheme.deepBlue),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Opening the map displays your device GPS position. Exact location sharing with responders still requires an active incident and your approval.',
                  style: TextStyle(color: AppTheme.deepBlue, fontSize: 11, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const StationsPage()),
          ),
          icon: const Icon(Icons.local_police_outlined),
          label: const Text('Find verified police stations'),
        ),
      ],
    ),
  );
}
