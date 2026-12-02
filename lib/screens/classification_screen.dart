import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';

class Classification extends StatelessWidget {
  const Classification({
    required this.scenario,
    required this.scenarios,
    required this.liveMode,
    required this.onCorrection,
    super.key,
  });
  final Scenario scenario;
  final List<Scenario> scenarios;
  final bool liveMode;
  final ValueChanged<String> onCorrection;

  Future<void> _showCorrectionPicker(BuildContext context) async {
    final selectedId = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Correct this context'),
        content: SizedBox(
          width: 360,
          child: ListView(
            shrinkWrap: true,
            children: scenarios
                .map(
                  (item) => ListTile(
                    title: Text(item.activity),
                    subtitle: Text(item.name),
                    trailing: item.id == scenario.id
                        ? const Icon(Icons.check, color: Color(0xffa64b34))
                        : null,
                    onTap: () => Navigator.pop(context, item.id),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
    if (selectedId != null) onCorrection(selectedId);
  }

  @override
  Widget build(BuildContext context) => StackLayout(
    children: [
      SectionCard(
        title: 'Classification pipeline',
        subtitle:
            'Signals flow through each stage before policies are generated.',
        children:
            [
                  'Sensor data',
                  'Feature extraction',
                  'Context classification',
                  'Current context',
                ]
                .map(
                  (step) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: Color(0xffa64b34),
                    ),
                    title: Text(
                      step,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      scenario.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10),
                    ),
                  ),
                )
                .toList(),
      ),
      Surface(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('CURRENT CLASSIFICATION'),
                    const SizedBox(height: 8),
                    Text(
                      scenario.activity,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      scenario.description,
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
      Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          onPressed: liveMode ? () => _showCorrectionPicker(context) : null,
          icon: const Icon(Icons.edit_outlined),
          label: Text(
            liveMode
                ? 'Correct this context'
                : 'Start live analysis to correct a context',
          ),
        ),
      ),
    ],
  );
}
