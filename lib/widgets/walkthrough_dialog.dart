import 'package:flutter/material.dart';

import '../models/context_models.dart';
import 'brand_widgets.dart';

class AdaptixWalkthrough extends StatefulWidget {
  const AdaptixWalkthrough({
    required this.onFinish,
    required this.onScreenChanged,
    super.key,
  });

  final VoidCallback onFinish;
  final ValueChanged<Screen> onScreenChanged;

  @override
  State<AdaptixWalkthrough> createState() => _AdaptixWalkthroughState();
}

class _AdaptixWalkthroughState extends State<AdaptixWalkthrough> {
  static const _steps = <(Screen, String, String, IconData, String)>[
    (
      Screen.overview,
      'Overview',
      'See the current context, device readings, policy summary, and health snapshot. Start or stop live analysis here.',
      Icons.radar,
      '01 / HOME',
    ),
    (
      Screen.sensors,
      'Sensor monitor',
      'Inspect live battery, network, motion, noise, light, and voice-activity signals. Connect a compatible Bluetooth watch from this section.',
      Icons.sensors_outlined,
      '02 / SENSORS',
    ),
    (
      Screen.classification,
      'Classification',
      'See how available signals become an activity context and confidence score. Correct a context when the classification is wrong.',
      Icons.document_scanner_outlined,
      '03 / CLASSIFICATION',
    ),
    (
      Screen.policy,
      'Policy engine',
      'Review the rules selected for the current context, including battery, network, and quiet-hours decisions.',
      Icons.tune,
      '04 / POLICY',
    ),
    (
      Screen.adaptive,
      'Adaptive behavior',
      'Compare default behavior with supported adaptations. Only controls available to the app and device are applied.',
      Icons.bolt_outlined,
      '05 / ADAPTIVE',
    ),
    (
      Screen.resources,
      'Resource monitor',
      'Review measured motion callbacks, sampling cadence, battery trend, and context changes. These are observations, not proof of savings.',
      Icons.speed,
      '06 / RESOURCES',
    ),
    (
      Screen.simulation,
      'Scenario lab',
      'Adjust example signals to explore how policies respond. Simulations do not change device state or add live analytics.',
      Icons.play_circle_outline,
      '07 / SCENARIOS',
    ),
    (
      Screen.timeline,
      'Event timeline',
      'Browse the local history of context changes and policy events. Clear local records from this section.',
      Icons.schedule,
      '08 / HISTORY',
    ),
    (
      Screen.analytics,
      'Analytics',
      'View real samples collected during live analysis, export CSV, and compare baseline with adaptive battery sessions.',
      Icons.bar_chart,
      '09 / ANALYTICS',
    ),
    (
      Screen.settings,
      'Settings & data',
      'Set thresholds, quiet hours, privacy choices, and optional device features. Review permissions or delete locally stored data here.',
      Icons.tune,
      '10 / CONTROL',
    ),
  ];

  var _index = 0;

  void _advance() {
    if (_index >= _steps.length - 1) {
      widget.onFinish();
      return;
    }
    setState(() => _index++);
    widget.onScreenChanged(_steps[_index].$1);
  }

  @override
  Widget build(BuildContext context) {
    final step = _steps[_index];
    final isLast = _index == _steps.length - 1;
    return Dialog(
      backgroundColor: AdaptixPalette.panel,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(4)),
        side: BorderSide(color: AdaptixPalette.ink, width: 1),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const AdaptixGlyph(size: 36),
                  const SizedBox(width: 12),
                  const Expanded(child: DraftingLabel('Adaptix / field guide')),
                  Text(
                    'FIG. ${(_index + 1).toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      color: AdaptixPalette.mutedInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Container(height: 1, color: AdaptixPalette.rule),
              const SizedBox(height: 24),
              Container(
                height: 128,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AdaptixPalette.paper,
                  border: Border.all(color: AdaptixPalette.rule),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Positioned.fill(
                      child: CustomPaint(painter: DraftingGridPainter()),
                    ),
                    Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        color: AdaptixPalette.panel,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AdaptixPalette.accent,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(step.$4, size: 34, color: AdaptixPalette.ink),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              DraftingLabel(step.$5),
              const SizedBox(height: 8),
              Text(
                step.$2,
                style: const TextStyle(
                  color: AdaptixPalette.ink,
                  fontFamily: 'serif',
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  height: 1.04,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                step.$3,
                style: const TextStyle(
                  color: AdaptixPalette.mutedInk,
                  fontSize: 14,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  TextButton(
                    onPressed: widget.onFinish,
                    child: Text(isLast ? 'Close guide' : 'Skip guide'),
                  ),
                  const Spacer(),
                  Text(
                    '${_index + 1} / ${_steps.length}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      color: AdaptixPalette.mutedInk,
                    ),
                  ),
                  const SizedBox(width: 14),
                  FilledButton(
                    onPressed: isLast ? widget.onFinish : _advance,
                    child: Text(isLast ? 'Done' : 'Next'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
