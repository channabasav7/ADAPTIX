import 'package:flutter/material.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';

class SimulationView extends StatefulWidget {
  const SimulationView({
    required this.scenario,
    required this.selectedId,
    required this.scenarios,
    required this.feedback,
    required this.noiseThreshold,
    required this.batteryThreshold,
    required this.onSelected,
    required this.onSimulate,
    required this.onAddScenario,
    required this.liveMode,
    super.key,
  });

  final Scenario scenario;
  final String selectedId, feedback;
  final List<Scenario> scenarios;
  final int noiseThreshold, batteryThreshold;
  final ValueChanged<String> onSelected;
  final ValueChanged<Scenario> onSimulate;
  final ValueChanged<Scenario> onAddScenario;
  final bool liveMode;

  @override
  State<SimulationView> createState() => _SimulationViewState();
}

class _SimulationViewState extends State<SimulationView> {
  late double battery;
  late double noise;
  late double speed;
  late double acceleration;
  late bool focusMode;

  Scenario get _baseScenario =>
      scenarioById(widget.selectedId, widget.scenarios);

  @override
  void initState() {
    super.initState();
    _resetInputs();
  }

  @override
  void didUpdateWidget(covariant SimulationView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) _resetInputs();
  }

  void _resetInputs() {
    final selected = _baseScenario;
    battery = selected.battery.toDouble();
    noise = selected.environment == 'Noisy' ? 80 : 35;
    speed = switch (selected.id) {
      'driving' => 8,
      'running' => 3,
      'walking' => 1,
      _ => 0,
    };
    acceleration = selected.motion == 'Low' ? 10 : 24;
    focusMode = selected.id == 'focus' || selected.id == 'night_focus';
  }

  Future<void> _createScenario(BuildContext context) async {
    final name = TextEditingController();
    var activity = 'Walking';
    var network = 'Wi-Fi';
    var batteryLevel = 60.0;
    var noisy = false;
    final created = await showDialog<Scenario>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Create a test scenario'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Scenario name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: activity,
                    decoration: const InputDecoration(labelText: 'Activity'),
                    items:
                        const [
                              'Walking',
                              'Running',
                              'Stationary',
                              'Driving',
                              'Navigation',
                              'Focus',
                            ]
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(value),
                              ),
                            )
                            .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => activity = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: network,
                    decoration: const InputDecoration(labelText: 'Network'),
                    items: const ['Wi-Fi', '5G', 'Poor network', 'Offline']
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => network = value);
                      }
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Noisy environment'),
                    value: noisy,
                    onChanged: (value) => setDialogState(() => noisy = value),
                  ),
                  Text('Battery: ${batteryLevel.round()}%'),
                  Slider(
                    value: batteryLevel,
                    min: 5,
                    max: 100,
                    divisions: 19,
                    label: '${batteryLevel.round()}%',
                    onChanged: (value) =>
                        setDialogState(() => batteryLevel = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final cleanName = name.text.trim();
                if (cleanName.isEmpty) return;
                final id = 'custom_${DateTime.now().microsecondsSinceEpoch}';
                final motion = activity == 'Stationary' || activity == 'Focus'
                    ? 'Low'
                    : 'High';
                Navigator.pop(
                  context,
                  Scenario(
                    id,
                    cleanName,
                    activity,
                    noisy ? 'Noisy' : 'Quiet',
                    batteryLevel.round(),
                    network,
                    motion,
                    80,
                    'Custom test scenario created by you.',
                  ),
                );
              },
              child: const Text('Save scenario'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (created != null) widget.onAddScenario(created);
  }

  @override
  Widget build(BuildContext context) {
    final base = _baseScenario;
    final simulated = scenarioFromSignals(
      base: base,
      battery: battery.round(),
      noiseDb: noise,
      speedMps: speed,
      motionMagnitude: acceleration,
      noiseThreshold: widget.noiseThreshold,
      focusMode: focusMode,
    );
    final before = policyFor(base, batteryThreshold: widget.batteryThreshold);
    final after = policyFor(
      simulated,
      batteryThreshold: widget.batteryThreshold,
    );
    final beforeByName = {for (final policy in before) policy.name: policy};
    final changedPolicies = after
        .where((policy) => beforeByName[policy.name]?.next != policy.next)
        .toList();

    return StackLayout(
      children: [
        const Notice(
          'Simulation only. Changing these controls never changes device sensors, system settings, or live analysis.',
        ),
        SectionCard(
          title: 'Interactive sensor inputs',
          subtitle:
              'Current preset: ${base.name} · Network remains ${base.network}.',
          children: [
            _SimulationSlider(
              label: 'Battery',
              value: battery,
              min: 5,
              max: 100,
              divisions: 95,
              display: '${battery.round()}%',
              onChanged: (value) => setState(() => battery = value),
            ),
            _SimulationSlider(
              label: 'Estimated ambient noise',
              value: noise,
              min: 30,
              max: 120,
              divisions: 90,
              display: '${noise.round()} dB',
              onChanged: (value) => setState(() => noise = value),
            ),
            _SimulationSlider(
              label: 'Speed',
              value: speed,
              min: 0,
              max: 12,
              divisions: 60,
              display: '${speed.toStringAsFixed(1)} m/s',
              onChanged: (value) => setState(() => speed = value),
            ),
            _SimulationSlider(
              label: 'Acceleration magnitude',
              value: acceleration,
              min: 0,
              max: 50,
              divisions: 100,
              display: '${acceleration.toStringAsFixed(1)} m/s²',
              onChanged: (value) => setState(() => acceleration = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('User-selected focus mode'),
              subtitle: const Text(
                'Explicit intent; this is not inferred from motion.',
              ),
              value: focusMode,
              onChanged: (value) => setState(() => focusMode = value),
            ),
          ],
        ),
        SectionCard(
          title: 'Simulated classification',
          subtitle: '${simulated.activity} · ${simulated.environment}',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Heuristic confidence'),
              subtitle: Text(simulated.description),
              trailing: Text(
                '${simulated.confidence}%',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Network input'),
              subtitle: Text(base.network),
              trailing: const Text('Preset'),
            ),
          ],
        ),
        SectionCard(
          title: 'Policy changes',
          subtitle: 'Compared with the selected preset; recommendations only.',
          children: changedPolicies.isEmpty
              ? const [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('No policy changes for these inputs yet.'),
                  ),
                ]
              : changedPolicies
                    .map(
                      (policy) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(policy.name),
                        subtitle: Text(
                          'Before: ${beforeByName[policy.name]!.next}',
                        ),
                        trailing: Text(
                          'After: ${policy.next}',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    )
                    .toList(),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            OutlinedButton.icon(
              onPressed: () => _createScenario(context),
              icon: const Icon(Icons.add),
              label: const Text('Create custom preset'),
            ),
            FilledButton.icon(
              onPressed: () => widget.onSimulate(simulated),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Record simulation'),
            ),
          ],
        ),
        if (widget.feedback.isNotEmpty)
          Text(
            widget.feedback,
            style: const TextStyle(
              color: Color(0xffa64b34),
              fontWeight: FontWeight.w700,
            ),
          ),
        if (widget.liveMode)
          const Text(
            'Live analysis may continue separately; these inputs do not alter its measurements.',
            style: TextStyle(fontSize: 12),
          ),
      ],
    );
  }
}

class _SimulationSlider extends StatelessWidget {
  const _SimulationSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value, min, max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Text(display),
        ],
      ),
      Slider(
        value: value.clamp(min, max).toDouble(),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
      ),
    ],
  );
}
