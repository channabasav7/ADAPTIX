import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';
import 'watch_sensor_monitor.dart';

class LiveSensorsView extends StatelessWidget {
  const LiveSensorsView({
    required this.scenario,
    required this.batteryThreshold,
    required this.noiseThreshold,
    required this.hapticsEnabled,
    required this.quietHoursActive,
    required this.microphoneGranted,
    required this.speechDetected,
    required this.voiceDetectionAvailable,
    required this.motionSensorAvailable,
    required this.liveMode,
    required this.liveBattery,
    required this.liveNetwork,
    required this.motionMagnitude,
    required this.ambientLightLux,
    required this.lightSensorAvailable,
    required this.noiseDb,
    required this.adaptiveVolume,
    required this.adaptiveBrightness,
    required this.feedback,
    required this.events,
    required this.permissionSummary,
    required this.onToggleLive,
    required this.onLowHeartRate,
    super.key,
  });

  final Scenario scenario;
  final int batteryThreshold;
  final int noiseThreshold;
  final bool hapticsEnabled;
  final bool quietHoursActive;
  final bool microphoneGranted;
  final bool speechDetected;
  final bool voiceDetectionAvailable;
  final bool motionSensorAvailable;
  final bool liveMode;
  final int liveBattery;
  final String liveNetwork;
  final double motionMagnitude;
  final double ambientLightLux;
  final bool lightSensorAvailable;
  final double noiseDb;
  final int adaptiveVolume;
  final double adaptiveBrightness;
  final String feedback;
  final List<String> events;
  final String permissionSummary;
  final VoidCallback onToggleLive;
  final ValueChanged<int> onLowHeartRate;

  @override
  Widget build(BuildContext context) => StackLayout(
    children: [
      WatchSensorMonitor(onLowHeartRate: onLowHeartRate),
      Surface(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final status = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    liveMode ? 'Live analysis active' : 'Live analysis paused',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    permissionSummary,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xff706f68),
                    ),
                  ),
                ],
              );
              final toggle = FilledButton.icon(
                onPressed: onToggleLive,
                icon: Icon(liveMode ? Icons.stop : Icons.play_arrow),
                label: Text(liveMode ? 'Stop live' : 'Start live'),
              );
              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    status,
                    const SizedBox(height: 12),
                    Align(alignment: Alignment.centerRight, child: toggle),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: status),
                  toggle,
                ],
              );
            },
          ),
        ),
      ),
      LayoutBuilder(
        builder: (_, constraints) {
          final count = constraints.maxWidth > 850
              ? 3
              : constraints.maxWidth > 540
              ? 2
              : 1;
          final battery = liveMode
              ? liveBattery.toDouble()
              : scenario.battery.toDouble();
          final light = liveMode
              ? (ambientLightLux / 1000).clamp(0.0, 1.0).toDouble()
              : 0.0;
          final noise = liveMode
              ? ((noiseDb - 30) / 90).clamp(0.0, 1.0).toDouble()
              : 0.0;
          final cards = <(IconData, String, String, double, String)>[
            (
              Icons.battery_std,
              'Battery',
              '${liveMode ? liveBattery : scenario.battery}%',
              battery / 100,
              (liveMode ? liveBattery : scenario.battery) <= batteryThreshold
                  ? 'Low reserve'
                  : 'Healthy reserve',
            ),
            (
              Icons.graphic_eq,
              'Ambient noise',
              !liveMode
                  ? 'Sensor idle'
                  : microphoneGranted
                  ? '${noiseDb.toStringAsFixed(1)} dB estimated'
                  : 'Microphone unavailable',
              noise,
              !liveMode
                  ? 'Waiting for live analysis'
                  : !microphoneGranted
                  ? 'Grant microphone access to detect noise'
                  : noiseDb >= noiseThreshold
                  ? 'Above threshold'
                  : 'Below threshold',
            ),
            (
              Icons.record_voice_over,
              'Voice activity',
              !liveMode
                  ? 'Sensor idle'
                  : !microphoneGranted
                  ? 'Microphone unavailable'
                  : !voiceDetectionAvailable
                  ? 'VAD unavailable'
                  : speechDetected
                  ? 'Speech detected'
                  : 'No speech detected',
              speechDetected ? 1.0 : 0.0,
              !liveMode
                  ? 'Waiting for live analysis'
                  : !microphoneGranted
                  ? 'Grant microphone access'
                  : !voiceDetectionAvailable
                  ? 'VAD unavailable on this platform'
                  : 'On-device detection; no transcription',
            ),
            (
              Icons.light_mode,
              'Ambient light',
              liveMode &&
                      defaultTargetPlatform == TargetPlatform.android &&
                      lightSensorAvailable
                  ? '${ambientLightLux.toStringAsFixed(0)} lux'
                  : liveMode
                  ? 'Unavailable on this platform'
                  : 'Sensor idle',
              light,
              !liveMode
                  ? 'Waiting for live mode'
                  : defaultTargetPlatform != TargetPlatform.android ||
                        !lightSensorAvailable
                  ? 'Ambient-light sensor unavailable'
                  : ambientLightLux < 50
                  ? 'Dim environment'
                  : 'Bright environment',
            ),
            (
              Icons.sensors,
              'Motion',
              !liveMode
                  ? scenario.motion
                  : motionSensorAvailable
                  ? '${motionMagnitude.toStringAsFixed(1)} m/s²'
                  : 'Unavailable on this platform',
              (motionMagnitude / 30).clamp(0.0, 1.0).toDouble(),
              !liveMode || motionSensorAvailable
                  ? speedLabel(motionMagnitude)
                  : 'No motion sensor available',
            ),
            (
              Icons.volume_up,
              'Media & notification volume',
              !liveMode
                  ? 'Unchanged'
                  : defaultTargetPlatform == TargetPlatform.android
                  ? '$adaptiveVolume%'
                  : 'System control unavailable',
              adaptiveVolume / 100,
              liveMode && defaultTargetPlatform != TargetPlatform.android
                  ? 'No system volume changes on this platform'
                  : liveMode
                  ? 'Restored when noise falls or analysis stops'
                  : 'Waiting for live mode',
            ),
            (
              Icons.brightness_6,
              'App brightness',
              liveMode
                  ? defaultTargetPlatform == TargetPlatform.android &&
                            lightSensorAvailable
                        ? '${(adaptiveBrightness * 100).toStringAsFixed(0)}%'
                        : 'System control unavailable'
                  : 'System default',
              adaptiveBrightness,
              !liveMode
                  ? 'Waiting for live mode'
                  : defaultTargetPlatform == TargetPlatform.android &&
                        lightSensorAvailable
                  ? 'Derived from ambient light'
                  : 'App brightness control unavailable',
            ),
          ];
          return GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: count,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: count == 1 ? 1.7 : 1.55,
            children: cards
                .map(
                  (card) => LiveGaugeCard(
                    icon: card.$1,
                    label: card.$2,
                    value: card.$3,
                    progress: card.$4,
                    detail: card.$5,
                    active: liveMode,
                  ),
                )
                .toList(),
          );
        },
      ),
      Surface(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('REAL-TIME ADAPTATION'),
              const SizedBox(height: 10),
              LiveActionRow(
                icon: Icons.volume_up,
                title: 'Noise response',
                detail: !liveMode
                    ? 'Waiting for microphone'
                    : !microphoneGranted
                    ? 'Allow microphone access to measure ambient noise'
                    : quietHoursActive
                    ? 'Quiet hours suppress automatic volume changes'
                    : defaultTargetPlatform == TargetPlatform.android
                    ? noiseDb >= noiseThreshold
                          ? 'Media and notification target: $adaptiveVolume%'
                          : 'Original volume retained below threshold'
                    : 'System volume unavailable; in-app cue only',
                active: liveMode,
              ),
              LiveActionRow(
                icon: Icons.record_voice_over,
                title: 'Voice activity',
                detail: !liveMode
                    ? 'Waiting for microphone'
                    : !microphoneGranted
                    ? 'Microphone access not granted'
                    : !voiceDetectionAvailable
                    ? 'Speech detection unavailable; noise monitoring continues'
                    : speechDetected
                    ? 'Speech present · not transcribed or saved'
                    : 'No speech currently detected',
                active:
                    liveMode &&
                    microphoneGranted &&
                    voiceDetectionAvailable &&
                    speechDetected,
              ),
              LiveActionRow(
                icon: Icons.vibration,
                title: 'Vibration cue',
                detail: liveMode
                    ? !microphoneGranted
                          ? 'Requires microphone access'
                          : quietHoursActive
                          ? 'Suppressed during scheduled quiet hours'
                          : defaultTargetPlatform == TargetPlatform.windows
                          ? 'Haptic feedback unavailable on Windows'
                          : hapticsEnabled
                          ? 'Brief cue ${noiseDb >= noiseThreshold ? 'active' : 'when noise exceeds threshold'}'
                          : 'Disabled in settings'
                    : 'Waiting for live analysis',
                active:
                    liveMode &&
                    microphoneGranted &&
                    !quietHoursActive &&
                    hapticsEnabled &&
                    (defaultTargetPlatform == TargetPlatform.android ||
                        defaultTargetPlatform == TargetPlatform.iOS) &&
                    noiseDb >= noiseThreshold,
              ),
              LiveActionRow(
                icon: Icons.light_mode,
                title: 'Light response',
                detail:
                    liveMode &&
                        defaultTargetPlatform == TargetPlatform.android &&
                        lightSensorAvailable
                    ? 'App brightness target: ${(adaptiveBrightness * 100).toStringAsFixed(0)}%'
                    : liveMode
                    ? 'Not available on this platform'
                    : 'Waiting for light sensor',
                active:
                    liveMode &&
                    defaultTargetPlatform == TargetPlatform.android &&
                    lightSensorAvailable,
              ),
              LiveActionRow(
                icon: Icons.wifi,
                title: 'Network adaptation',
                detail: liveMode ? liveNetwork : 'Sensor idle',
                active: liveMode,
              ),
              LiveActionRow(
                icon: Icons.power_settings_new,
                title: 'Battery policy',
                detail: liveMode
                    ? liveBattery <= batteryThreshold
                          ? 'Low-battery policies active in Adaptix'
                          : 'Normal power policy'
                    : 'Waiting for battery sensor',
                active: liveMode,
              ),
            ],
          ),
        ),
      ),
      if (events.isNotEmpty)
        SectionCard(
          title: 'Live change feed',
          subtitle: feedback.isEmpty ? 'Newest changes appear here' : feedback,
          children: events
              .take(5)
              .map(
                (event) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.bolt,
                    size: 18,
                    color: Color(0xffa64b34),
                  ),
                  title: Text(event, style: const TextStyle(fontSize: 12)),
                ),
              )
              .toList(),
        ),
    ],
  );
}
