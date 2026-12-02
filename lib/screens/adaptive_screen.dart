import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';

class Adaptive extends StatelessWidget {
  const Adaptive({
    required this.scenario,
    required this.liveMode,
    required this.quietHoursActive,
    required this.batteryThreshold,
    required this.noiseThreshold,
    required this.noisyVolumeTarget,
    required this.hapticsEnabled,
    required this.automaticFlashlightEnabled,
    required this.flashlightActive,
    required this.baselineEvaluation,
    required this.motionSensorAvailable,
    required this.lightSensorAvailable,
    required this.adaptiveVolume,
    required this.adaptiveBrightness,
    required this.motionSamplingPeriod,
    super.key,
  });

  final Scenario scenario;
  final bool liveMode;
  final bool quietHoursActive;
  final int batteryThreshold;
  final int noiseThreshold;
  final int noisyVolumeTarget;
  final bool hapticsEnabled;
  final bool automaticFlashlightEnabled;
  final bool flashlightActive;
  final bool baselineEvaluation;
  final bool motionSensorAvailable;
  final bool lightSensorAvailable;
  final int adaptiveVolume;
  final double adaptiveBrightness;
  final Duration motionSamplingPeriod;

  @override
  Widget build(BuildContext context) {
    final android = defaultTargetPlatform == TargetPlatform.android;
    final lowBattery = scenario.battery <= batteryThreshold;
    final noisy = scenario.environment == 'Noisy';
    final volumeApplied =
        liveMode &&
        android &&
        noisy &&
        !quietHoursActive &&
        !baselineEvaluation;

    return StackLayout(
      children: [
        const Notice(
          'This view separates controls actually applied by Adaptix from capabilities the mobile operating system does not expose.',
        ),
        SectionCard(
          title: 'Applied device behavior',
          subtitle: baselineEvaluation
              ? 'Baseline evaluation · device adaptations are suppressed.'
              : liveMode
              ? '${scenario.activity} · ${scenario.battery}% battery · ${scenario.environment}'
              : 'Start live analysis to apply device adaptations.',
          children: [
            _ActionRow(
              title: 'Motion sensor sampling',
              value: !liveMode || !motionSensorAvailable
                  ? 'Not active'
                  : '${(1000 / motionSamplingPeriod.inMilliseconds).toStringAsFixed(1)} Hz',
              detail: !liveMode || !motionSensorAvailable
                  ? 'Requires live analysis and a motion sensor'
                  : baselineEvaluation
                  ? 'Normal sampling retained during baseline evaluation'
                  : lowBattery
                  ? 'Reduced at or below the $batteryThreshold% battery threshold'
                  : 'Normal cadence above the $batteryThreshold% threshold',
              active: liveMode && motionSensorAvailable,
            ),
            _ActionRow(
              title: 'App-window brightness',
              value:
                  !liveMode ||
                      !android ||
                      !lightSensorAvailable ||
                      baselineEvaluation
                  ? 'Not applied'
                  : '${(adaptiveBrightness * 100).round()}%',
              detail: baselineEvaluation
                  ? 'Suppressed during baseline evaluation'
                  : android && lightSensorAvailable
                  ? 'Adapted from ambient light; affects Adaptix only'
                  : 'Android ambient-light sensor required',
              active:
                  liveMode &&
                  android &&
                  lightSensorAvailable &&
                  !baselineEvaluation,
            ),
            _ActionRow(
              title: 'Media and notification volume',
              value: !liveMode || !android
                  ? 'Not applied'
                  : baselineEvaluation
                  ? 'Original retained'
                  : volumeApplied
                  ? '$adaptiveVolume% current'
                  : 'Original retained',
              detail: !android
                  ? 'System volume changes are not available on this platform'
                  : baselineEvaluation
                  ? 'Suppressed during baseline evaluation'
                  : quietHoursActive
                  ? 'Noise response is suppressed during quiet hours'
                  : noisy
                  ? 'Noisy environment · configured target $noisyVolumeTarget%'
                  : 'Applied only when noise exceeds $noiseThreshold dB',
              active: volumeApplied,
            ),
            _ActionRow(
              title: 'Automatic flashlight',
              value: baselineEvaluation
                  ? 'Suppressed'
                  : !liveMode || !android
                  ? 'Not active'
                  : !automaticFlashlightEnabled
                  ? 'Disabled'
                  : flashlightActive
                  ? 'On'
                  : 'Armed',
              detail: automaticFlashlightEnabled
                  ? baselineEvaluation
                        ? 'Suppressed during baseline evaluation'
                        : 'Live Android analysis · darkness threshold 1 lux'
                  : 'Opt in from Settings',
              active:
                  liveMode &&
                  android &&
                  automaticFlashlightEnabled &&
                  flashlightActive &&
                  !baselineEvaluation,
            ),
            _ActionRow(
              title: 'Haptic cue',
              value: baselineEvaluation
                  ? 'Suppressed'
                  : !hapticsEnabled
                  ? 'Disabled'
                  : 'Configured',
              detail: quietHoursActive
                  ? 'Suppressed during quiet hours'
                  : baselineEvaluation
                  ? 'Suppressed during baseline evaluation'
                  : 'Short cue when a loud environment is first detected',
              active:
                  liveMode &&
                  hapticsEnabled &&
                  noisy &&
                  !quietHoursActive &&
                  !baselineEvaluation,
            ),
          ],
        ),
        SectionCard(
          title: 'System-level recommendations',
          subtitle:
              'Suggestions only; Adaptix cannot enforce these for other apps.',
          children:
              policyFor(
                    scenario,
                    batteryThreshold: batteryThreshold,
                    quietHoursActive: quietHoursActive,
                  )
                  .where(
                    (policy) => [
                      'Normal notifications',
                      'Low priority alerts',
                      'Background sync',
                      'Large downloads',
                      'Background tasks',
                    ].contains(policy.name),
                  )
                  .map(
                    (policy) => _ActionRow(
                      title: policy.name,
                      value: policy.next,
                      detail: '${policy.reason} Recommendation only.',
                      active: false,
                    ),
                  )
                  .toList(),
        ),
      ],
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.title,
    required this.value,
    required this.detail,
    required this.active,
  });

  final String title;
  final String value;
  final String detail;
  final bool active;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      active ? Icons.check_circle_outline : Icons.info_outline,
      color: active ? const Color(0xffa64b34) : null,
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(detail),
    trailing: SizedBox(
      width: 110,
      child: Text(
        value,
        textAlign: TextAlign.end,
        softWrap: true,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}
