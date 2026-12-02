import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';

class PolicyView extends StatelessWidget {
  const PolicyView({
    required this.scenario,
    required this.batteryThreshold,
    required this.quietHoursActive,
    required this.liveMode,
    super.key,
  });
  final Scenario scenario;
  final int batteryThreshold;
  final bool quietHoursActive;
  final bool liveMode;
  @override
  Widget build(BuildContext context) => StackLayout(
    children: [
      if (!liveMode)
        const Notice(
          'This policy is generated from a sample scenario, not live device state.',
        ),
      Surface(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('CURRENT CONTEXT'),
                    const SizedBox(height: 6),
                    Text(
                      '${scenario.activity} · ${scenario.environment}',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${scenario.battery}% battery · ${scenario.network} · ${scenario.motion} motion',
                      style: const TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
              if (!liveMode) Confidence(value: scenario.confidence),
            ],
          ),
        ),
      ),
      SectionCard(
        title: 'Dynamic policy engine',
        subtitle: 'Resource decisions generated for the current context.',
        children: policyWidgets(
          scenario,
          batteryThreshold: batteryThreshold,
          quietHoursActive: quietHoursActive,
        ),
      ),
      const Notice(
        'Live actions are marked on Adaptive behavior. System-wide notification, network, CPU, and other-app policies are recommendations only.',
      ),
    ],
  );
}
