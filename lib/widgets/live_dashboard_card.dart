import 'package:flutter/material.dart';

import 'common_widgets.dart';

class LiveDashboardCard extends StatelessWidget {
  const LiveDashboardCard({
    required this.liveMode,
    required this.battery,
    required this.network,
    required this.noiseDb,
    required this.microphoneAvailable,
    required this.motionAvailable,
    required this.motion,
    required this.sessionDuration,
    required this.sampleCount,
    required this.onToggle,
    required this.onSensors,
    required this.onAnalytics,
    super.key,
  });

  final bool liveMode;
  final int battery;
  final String network;
  final double noiseDb;
  final bool microphoneAvailable;
  final bool motionAvailable;
  final double motion;
  final Duration sessionDuration;
  final int sampleCount;
  final VoidCallback onToggle;
  final VoidCallback onSensors;
  final VoidCallback onAnalytics;

  @override
  Widget build(BuildContext context) => Surface(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                liveMode ? Icons.sensors : Icons.sensors_off,
                color: liveMode ? const Color(0xffa64b34) : Colors.black54,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('LIVE ANALYSIS'),
                    Text(
                      liveMode ? 'Analysis is running' : 'Analysis is off',
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: liveMode ? const Color(0xffa64b34) : Colors.black26,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            liveMode
                ? 'Readings update while analysis is active. Stop it whenever you are done.'
                : 'Start to collect this phone’s available live signals. You can stop analysis at any time.',
            style: const TextStyle(
              color: Color(0xff706f68),
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (liveMode) ...[
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 340 ? 1 : 3;
                return GridView.count(
                  crossAxisCount: columns,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: columns == 1 ? 5 : 1.4,
                  children: [
                    _LiveReading(
                      icon: Icons.battery_std,
                      label: 'Battery',
                      value: '$battery%',
                    ),
                    _LiveReading(
                      icon: Icons.wifi,
                      label: 'Network',
                      value: network,
                    ),
                    _LiveReading(
                      icon: Icons.graphic_eq,
                      label: 'Noise estimate',
                      value: microphoneAvailable
                          ? '${noiseDb.toStringAsFixed(0)} dB'
                          : 'Unavailable',
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                Text(
                  'Session ${_formatDuration(sessionDuration)}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: Color(0xff706f68),
                  ),
                ),
                Text(
                  '$sampleCount saved readings',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: Color(0xff706f68),
                  ),
                ),
                Text(
                  motionAvailable
                      ? '${motion.toStringAsFixed(1)} m/s² motion'
                      : 'Motion unavailable',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: Color(0xff706f68),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onToggle,
                icon: Icon(
                  liveMode ? Icons.stop_circle_outlined : Icons.play_arrow,
                ),
                label: Text(
                  liveMode ? 'Stop live analysis' : 'Start live analysis',
                ),
              ),
              if (liveMode) ...[
                OutlinedButton.icon(
                  onPressed: onSensors,
                  icon: const Icon(Icons.sensors, size: 18),
                  label: const Text('Sensors'),
                ),
                OutlinedButton.icon(
                  onPressed: onAnalytics,
                  icon: const Icon(Icons.show_chart, size: 18),
                  label: const Text('Analytics'),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );

  static String _formatDuration(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    if (minutes > 0) return '${minutes}m ${seconds}s';
    return '${seconds}s';
  }
}

class _LiveReading extends StatelessWidget {
  const _LiveReading({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(9),
    decoration: const BoxDecoration(
      color: Color(0xfff3f0e8),
      border: Border.fromBorderSide(BorderSide(color: Color(0xffdfd6c9))),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: const Color(0xffa64b34)),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ],
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ],
    ),
  );
}
