import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';

class AnalyticsView extends StatelessWidget {
  const AnalyticsView({
    required this.samples,
    required this.evaluationSessions,
    required this.activeEvaluation,
    required this.runtimeComparison,
    required this.liveMode,
    required this.liveBattery,
    required this.onExport,
    required this.onStartEvaluation,
    required this.onStopEvaluation,
    super.key,
  });

  final List<AnalyticsSample> samples;
  final List<BatteryEvaluationSession> evaluationSessions;
  final BatteryEvaluationSession? activeEvaluation;
  final BatteryRuntimeComparison? runtimeComparison;
  final bool liveMode;
  final int liveBattery;
  final VoidCallback onExport;
  final ValueChanged<String> onStartEvaluation;
  final VoidCallback onStopEvaluation;

  @override
  Widget build(BuildContext context) {
    final supportedPlatform =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final latestNoise = samples.isEmpty || samples.first.noise == null
        ? 'not available'
        : '${samples.first.noise!.toStringAsFixed(0)} dB estimated';
    return StackLayout(
      children: [
        const Notice(
          'These readings are collected locally while Live analysis is active. No demo trend data is shown.',
        ),
        SectionCard(
          title: 'Baseline vs. adaptive battery evaluation',
          subtitle: 'Run comparable sessions on this device. Each session needs at least 30 minutes and 1% battery discharge.',
          children: [
            if (activeEvaluation case final active?)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${active.mode == 'baseline' ? 'Baseline' : 'Adaptive'} session in progress',
                ),
                subtitle: Text(
                  'Started at ${active.startBatteryPercent}% battery · ${active.startedAt.toLocal()}',
                ),
                trailing: OutlinedButton(
                  onPressed: onStopEvaluation,
                  child: const Text('Finish'),
                ),
              )
            else ...[
              const Text(
                'Start live analysis first. Baseline keeps Adaptix adaptations off; adaptive enables the configured supported controls.',
              ),
              if (!supportedPlatform)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Battery evaluation is supported on Android and iOS only.',
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: liveMode && supportedPlatform
                        ? () => onStartEvaluation('baseline')
                        : null,
                    child: const Text('Start baseline'),
                  ),
                  FilledButton(
                    onPressed: liveMode && supportedPlatform
                        ? () => onStartEvaluation('adaptive')
                        : null,
                    child: const Text('Start adaptive'),
                  ),
                ],
              ),
            ],
            if (runtimeComparison != null) ...[
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${runtimeComparison!.estimatedMinutesGained >= 0 ? '+' : ''}${runtimeComparison!.estimatedMinutesGained.round()} min estimated at $liveBattery% battery',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  'Observed discharge: baseline ${runtimeComparison!.baselineDischargePercentPerHour.toStringAsFixed(2)}%/h · adaptive ${runtimeComparison!.adaptiveDischargePercentPerHour.toStringAsFixed(2)}%/h. Estimate only; battery percentage is coarse and conditions may differ.',
                ),
              ),
            ] else
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Runtime estimate unavailable until comparable baseline and adaptive sessions meet the minimum duration and discharge requirements.',
                ),
              ),
            if (evaluationSessions.isNotEmpty)
              ...evaluationSessions.reversed
                  .take(4)
                  .map(
                    (session) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${session.mode == 'baseline' ? 'Baseline' : 'Adaptive'} · ${session.startBatteryPercent}% → ${session.endBatteryPercent ?? 'unfinished'}%',
                      ),
                      subtitle: Text(
                        '${session.startedAt.toLocal()} · ${_formatDuration(session.duration)} · ${session.isUsable ? 'usable for estimate' : 'insufficient data'}',
                      ),
                    ),
                  ),
          ],
        ),
        SectionCard(
          title: 'Analytics',
          subtitle: '${samples.length} measured samples',
          action: samples.isEmpty ? null : onExport,
          actionLabel: 'Export CSV',
          children: [
            const Wrap(
              spacing: 16,
              children: [
                ChartLegend(color: Color(0xff706f68), label: 'Battery level'),
                ChartLegend(
                  color: Color(0xffa64b34),
                  label: 'Estimated noise (scaled)',
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (samples.length < 2)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Not enough live data yet. Keep Live analysis running for at least 30 seconds to build a trend.',
                ),
              )
            else
              SizedBox(
                height: 220,
                width: double.infinity,
                child: CustomPaint(painter: ChartPainter(samples.toList())),
              ),
            if (samples.isNotEmpty)
              Text(
                'Latest: ${samples.first.context} · ${samples.first.battery}% battery · Noise: $latestNoise',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ],
    );
  }

  static String _formatDuration(Duration? duration) {
    if (duration == null) return 'incomplete';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    return hours > 0 ? '${hours}h ${minutes}m' : '${minutes}m';
  }
}

class ChartPainter extends CustomPainter {
  const ChartPainter(this.samples);
  final List<AnalyticsSample> samples;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2 || size.isEmpty) return;
    final batteryPaint = Paint()
      ..color = const Color(0xff706f68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final noisePaint = Paint()
      ..color = const Color(0xffa64b34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    Path line(List<double> values) {
      final path = Path();
      for (var i = 0; i < values.length; i++) {
        final point = Offset(
          size.width * i / (values.length - 1).clamp(1, 100000),
          size.height * (1 - values[i].clamp(0, 100) / 100),
        );
        i == 0
            ? path.moveTo(point.dx, point.dy)
            : path.lineTo(point.dx, point.dy);
      }
      return path;
    }

    final shown = samples.take(50).toList().reversed.toList();
    canvas.drawPath(
      line(shown.map((sample) => sample.battery.toDouble()).toList()),
      batteryPaint,
    );
    final noiseValues = shown
        .where((sample) => sample.noise != null)
        .map((sample) => ((sample.noise! - 30) / 0.9).clamp(0, 100).toDouble())
        .toList();
    if (noiseValues.length > 1) {
      canvas.drawPath(line(noiseValues), noisePaint);
    }
  }

  @override
  bool shouldRepaint(covariant ChartPainter oldDelegate) =>
      oldDelegate.samples.length != samples.length ||
      (samples.isNotEmpty &&
          oldDelegate.samples.first.timestamp != samples.first.timestamp);
}

class ChartLegend extends StatelessWidget {
  const ChartLegend({required this.color, required this.label, super.key});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          softWrap: true,
          style: const TextStyle(fontSize: 11),
        ),
      ),
    ],
  );
}
