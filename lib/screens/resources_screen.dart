import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';

class Resources extends StatelessWidget {
  const Resources({
    required this.scenario,
    required this.samples,
    required this.liveMode,
    required this.motionSampleCount,
    required this.motionSamplingPeriod,
    required this.motionSessionDuration,
    super.key,
  });

  final Scenario scenario;
  final List<AnalyticsSample> samples;
  final bool liveMode;
  final int motionSampleCount;
  final Duration motionSamplingPeriod;
  final Duration motionSessionDuration;

  @override
  Widget build(BuildContext context) {
    final orderedSamples = samples.toList()
      ..sort((first, second) => first.timestamp.compareTo(second.timestamp));
    var contextChanges = 0;
    for (var index = 1; index < orderedSamples.length; index++) {
      if (orderedSamples[index].context != orderedSamples[index - 1].context) {
        contextChanges++;
      }
    }

    final intervalMs = motionSamplingPeriod.inMilliseconds;
    final requestedHz = intervalMs > 0 ? 1000 / intervalMs : 0.0;
    final baselineReduction = ((1 - requestedHz / 5) * 100).round().clamp(
      0,
      100,
    );
    final observedBattery = orderedSamples.length < 2
        ? 'Collect more live samples'
        : '${orderedSamples.first.battery}% → ${orderedSamples.last.battery}%';

    return StackLayout(
      children: [
        const Notice(
          'These are on-device observations, not controlled battery, CPU, or network benchmarks. Compare repeated runs under similar conditions before claiming savings.',
        ),
        SectionCard(
          title: 'Measured resource behavior',
          subtitle: liveMode
              ? 'Live session · ${_formatDuration(motionSessionDuration)} elapsed'
              : 'Most recent live session · ${_formatDuration(motionSessionDuration)}',
          children: [
            _MetricRow(
              label: 'Accelerometer callbacks',
              value: '$motionSampleCount',
              detail: liveMode
                  ? 'Observed during this session'
                  : 'Observed during the last session',
            ),
            _MetricRow(
              label: 'Requested motion cadence',
              value: '${requestedHz.toStringAsFixed(1)} Hz',
              detail:
                  '$intervalMs ms interval · $baselineReduction% fewer requested samples than the 5 Hz normal cadence',
            ),
            _MetricRow(
              label: 'Recorded battery trend',
              value: observedBattery,
              detail:
                  '${orderedSamples.length} analytics samples, recorded every 15 seconds during live analysis',
            ),
            _MetricRow(
              label: 'Context transitions',
              value: '$contextChanges',
              detail: 'Transitions observed across stored live analytics',
            ),
            _MetricRow(
              label: 'Current context',
              value: '${scenario.activity} · ${scenario.environment}',
              detail: '${scenario.battery}% battery · ${scenario.network}',
            ),
          ],
        ),
        const SectionCard(
          title: 'What the prototype can control',
          subtitle: 'Actions depend on the platform and granted permissions.',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Adaptive sampling'),
              subtitle: Text(
                'Android and iOS motion sampling slows from 5 Hz to 1 Hz at the configured low-battery threshold.',
              ),
              trailing: Icon(Icons.sensors),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Display and audio'),
              subtitle: Text(
                'Android app-window brightness follows ambient light; media and notification volume respond to noise.',
              ),
              trailing: Icon(Icons.tune),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Other apps and network'),
              subtitle: Text(
                'Background sync, CPU scheduling, and other apps’ screen activity are recommendations; mobile operating systems do not grant this app control over them.',
              ),
              trailing: Icon(Icons.info_outline),
            ),
          ],
        ),
      ],
    );
  }

  static String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes == 0 ? '${seconds}s' : '${minutes}m ${seconds}s';
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(detail),
    trailing: Text(
      value,
      style: const TextStyle(
        color: Color(0xffa64b34),
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}
