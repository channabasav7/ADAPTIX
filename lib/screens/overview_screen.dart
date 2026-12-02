import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';
import '../widgets/live_dashboard_card.dart';

class Overview extends StatelessWidget {
  const Overview({
    required this.scenario,
    required this.batteryThreshold,
    required this.quietHoursActive,
    required this.liveMode,
    required this.liveBattery,
    required this.liveNetwork,
    required this.noiseDb,
    required this.noiseThreshold,
    required this.motionMagnitude,
    required this.microphoneGranted,
    required this.motionSensorAvailable,
    required this.healthStatus,
    required this.healthLoading,
    required this.heartRateBpm,
    required this.healthSteps,
    required this.activeCalories,
    required this.bloodOxygenPercent,
    required this.sleepSessionMinutes,
    required this.liveSessionDuration,
    required this.sampleCount,
    required this.onReadHealth,
    required this.onToggleLive,
    required this.onNavigate,
    super.key,
  });
  final Scenario scenario;
  final int batteryThreshold;
  final bool quietHoursActive;
  final bool liveMode;
  final int liveBattery;
  final String liveNetwork;
  final double noiseDb;
  final int noiseThreshold;
  final double motionMagnitude;
  final bool microphoneGranted;
  final bool motionSensorAvailable;
  final String healthStatus;
  final bool healthLoading;
  final double? heartRateBpm;
  final int? healthSteps;
  final double? activeCalories;
  final double? bloodOxygenPercent;
  final int? sleepSessionMinutes;
  final Duration liveSessionDuration;
  final int sampleCount;
  final VoidCallback onReadHealth;
  final VoidCallback onToggleLive;
  final ValueChanged<Screen> onNavigate;
  @override
  Widget build(BuildContext context) => StackLayout(
    children: [
      Surface(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(
                liveMode ? 'LIVE DEVICE CONTEXT' : 'SAMPLE SCENARIO / FIG. 01',
              ),
              const SizedBox(height: 10),
              Text(
                '${scenario.activity} · ${scenario.environment}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 29,
                  height: 1.03,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                liveMode
                    ? 'A live reading of this device and its surroundings.'
                    : 'An example only. Start live analysis to read this device.',
                style: const TextStyle(
                  color: Color(0xff706f68),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 7,
                runSpacing: 6,
                children: [
                  Tag(Icons.battery_std, '${scenario.battery}% battery'),
                  Tag(Icons.signal_cellular_alt, scenario.network),
                  Tag(Icons.directions_run, '${scenario.motion} motion'),
                ],
              ),
              if (!liveMode) ...[
                const SizedBox(height: 16),
                Text(
                  'Context confidence   ${scenario.confidence}%',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: Color(0xff706f68),
                  ),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: scenario.confidence / 100,
                  minHeight: 3,
                  color: const Color(0xffa64b34),
                  backgroundColor: const Color(0xffdfd6c9),
                ),
              ],
            ],
          ),
        ),
      ),
      LiveDashboardCard(
        liveMode: liveMode,
        battery: liveMode ? liveBattery : scenario.battery,
        network: liveMode ? liveNetwork : scenario.network,
        noiseDb: noiseDb,
        microphoneAvailable: microphoneGranted,
        motionAvailable: motionSensorAvailable,
        motion: motionMagnitude,
        sessionDuration: liveSessionDuration,
        sampleCount: sampleCount,
        onToggle: onToggleLive,
        onSensors: () => onNavigate(Screen.sensors),
        onAnalytics: () => onNavigate(Screen.analytics),
      ),
      if (!liveMode)
        const Notice(
          'This overview is showing sample values. Scenario Lab is for testing; live analytics only use real sensor samples.',
        ),
      Metrics(
        scenario: scenario,
        liveMode: liveMode,
        noiseDb: noiseDb,
        batteryThreshold: batteryThreshold,
      ),
      SectionCard(
        title: liveMode ? 'Live sensor snapshot' : 'Scenario signal preview',
        subtitle: liveMode
            ? 'Measured on this device during live analysis'
            : 'Illustrative inputs only · not measured from this device',
        action: () => onNavigate(Screen.sensors),
        children: liveMode
            ? [
                Reading(
                  'Battery',
                  '$liveBattery%',
                  liveBattery <= batteryThreshold
                      ? 'Below configured threshold'
                      : 'Above configured threshold',
                  Icons.battery_std,
                ),
                Reading(
                  'Network',
                  liveNetwork,
                  'Current connection state',
                  Icons.signal_cellular_alt,
                ),
                Reading(
                  'Motion',
                  motionSensorAvailable
                      ? '${motionMagnitude.toStringAsFixed(1)} m/s²'
                      : 'Unavailable',
                  motionSensorAvailable
                      ? 'Accelerometer / location'
                      : 'Motion sensor unavailable on this platform',
                  Icons.directions_run,
                ),
                Reading(
                  'Ambient noise',
                  microphoneGranted
                      ? '${noiseDb.toStringAsFixed(0)} dB estimated'
                      : 'Unavailable',
                  microphoneGranted
                      ? noiseDb >= noiseThreshold
                            ? 'Above configured threshold'
                            : 'Below configured threshold'
                      : 'Microphone access not granted',
                  Icons.graphic_eq,
                ),
              ].map((reading) => SignalRow(reading: reading)).toList()
            : readingsFor(scenario)
                  .take(4)
                  .map((reading) => SignalRow(reading: reading))
                  .toList(),
      ),
      SectionCard(
        title: 'Policy in effect',
        subtitle: 'Selected actions for this context',
        action: () => onNavigate(Screen.policy),
        children: policyWidgets(
          scenario,
          batteryThreshold: batteryThreshold,
          quietHoursActive: quietHoursActive,
        ),
      ),
      SectionCard(
        title: 'Watch health snapshot',
        subtitle: defaultTargetPlatform == TargetPlatform.iOS
            ? 'Apple Health · read-only · refreshed on request'
            : defaultTargetPlatform == TargetPlatform.android
            ? 'Health Connect · read-only · refreshed on request'
            : 'Health data is not available on this platform.',
        children: [
          Text(healthStatus),
          if (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android) ...[
            if (healthLoading)
              const LinearProgressIndicator()
            else ...[
              SignalRow(
                reading: Reading(
                  'Heart rate',
                  heartRateBpm == null
                      ? 'No recent sample'
                      : '${heartRateBpm!.toStringAsFixed(0)} bpm',
                  'Latest synced sample from the last 7 days',
                  Icons.favorite_outline,
                ),
              ),
              SignalRow(
                reading: Reading(
                  'Steps today',
                  healthSteps?.toString() ?? 'No sample',
                  'Total recorded since midnight',
                  Icons.directions_walk,
                ),
              ),
              SignalRow(
                reading: Reading(
                  'Active energy',
                  activeCalories == null
                      ? 'No sample'
                      : '${activeCalories!.toStringAsFixed(0)} kcal',
                  'Total recorded since midnight',
                  Icons.local_fire_department_outlined,
                ),
              ),
              if (defaultTargetPlatform == TargetPlatform.android) ...[
                SignalRow(
                  reading: Reading(
                    'Blood oxygen',
                    bloodOxygenPercent == null
                        ? 'No recent sample'
                        : '${bloodOxygenPercent!.toStringAsFixed(0)}%',
                    'Latest Health Connect sample from the last 7 days',
                    Icons.bloodtype_outlined,
                  ),
                ),
                SignalRow(
                  reading: Reading(
                    'Last sleep session',
                    sleepSessionMinutes == null
                        ? 'No recent sample'
                        : '${sleepSessionMinutes! ~/ 60}h ${sleepSessionMinutes! % 60}m',
                    'Latest synced session from the last 7 days',
                    Icons.bedtime_outlined,
                  ),
                ),
              ],
            ],
            FilledButton.icon(
              onPressed: healthLoading ? null : onReadHealth,
              icon: const Icon(Icons.sync),
              label: Text(
                healthLoading ? 'Reading health data' : 'Connect / refresh',
              ),
            ),
          ],
        ],
      ),
    ],
  );
}
