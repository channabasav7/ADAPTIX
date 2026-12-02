import 'package:flutter/material.dart';

import '../models/context_models.dart';
import 'brand_widgets.dart';

class Metrics extends StatelessWidget {
  const Metrics({
    required this.scenario,
    required this.liveMode,
    required this.noiseDb,
    required this.batteryThreshold,
    super.key,
  });
  final Scenario scenario;
  final bool liveMode;
  final double noiseDb;
  final int batteryThreshold;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      final count = constraints.maxWidth > 700 ? 4 : 2;
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: count,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: constraints.maxWidth < 400 ? 1.2 : 1.5,
        children: [
          Metric(
            label: 'Battery',
            value: '${scenario.battery}%',
            detail: scenario.battery <= batteryThreshold
                ? 'Low reserve'
                : 'Healthy reserve',
            icon: Icons.battery_std,
          ),
          Metric(
            label: 'Connectivity',
            value: scenario.network,
            detail: scenario.network == 'Offline'
                ? 'Offline'
                : 'Network available',
            icon: Icons.wifi,
          ),
          Metric(
            label: 'Motion',
            value: scenario.motion,
            detail: '${scenario.activity} detected',
            icon: Icons.directions_run,
          ),
          Metric(
            label: liveMode ? 'Ambient noise' : 'Confidence',
            value: liveMode
                ? '${noiseDb.toStringAsFixed(0)} dB'
                : '${scenario.confidence}%',
            detail: liveMode
                ? 'Live microphone estimate'
                : scenario.description,
            icon: liveMode ? Icons.graphic_eq : Icons.verified_outlined,
          ),
        ],
      );
    },
  );
}

class Metric extends StatelessWidget {
  const Metric({
    required this.label,
    required this.value,
    required this.detail,
    required this.icon,
    super.key,
  });
  final String label, value, detail;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Surface(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: AdaptixPalette.mutedInk,
                    letterSpacing: 0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 18, color: AdaptixPalette.accent),
            ],
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'serif',
              fontSize: 25,
              height: 1.0,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AdaptixPalette.mutedInk,
            ),
          ),
        ],
      ),
    ),
  );
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.title,
    required this.subtitle,
    required this.children,
    this.action,
    this.actionLabel = 'View all',
    super.key,
  });
  final String title, subtitle, actionLabel;
  final List<Widget> children;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => Surface(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 20,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.45,
                        color: AdaptixPalette.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              if (action != null)
                TextButton(
                  onPressed: action,
                  child: Text(
                    actionLabel,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

class Surface extends StatelessWidget {
  const Surface({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: AdaptixPalette.panel,
    surfaceTintColor: Colors.transparent,
    shadowColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(4),
      side: const BorderSide(color: AdaptixPalette.rule),
    ),
    child: child,
  );
}

class StackLayout extends StatelessWidget {
  const StackLayout({required this.children, super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    children: children
        .map(
          (child) =>
              Padding(padding: const EdgeInsets.only(bottom: 16), child: child),
        )
        .toList(),
  );
}

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontFamily: 'monospace',
      fontSize: 10,
      letterSpacing: 1.0,
      fontWeight: FontWeight.w700,
      color: AdaptixPalette.accent,
    ),
  );
}

class Confidence extends StatelessWidget {
  const Confidence({required this.value, super.key});
  final int value;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        width: 80,
        height: 80,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: value / 100,
              color: const Color(0xffa64b34),
              backgroundColor: const Color(0xffdfd6c9),
              strokeWidth: 7,
            ),
            Text(
              '$value%',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
      const SizedBox(height: 5),
      const Text(
        'Context confidence',
        style: TextStyle(fontSize: 10, color: Colors.black54),
      ),
    ],
  );
}

class Tag extends StatelessWidget {
  const Tag(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: AdaptixPalette.accentWash,
      border: Border.all(color: AdaptixPalette.rule),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: AdaptixPalette.accent),
        const SizedBox(width: 6),
        Text(
          text,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 9,
            color: AdaptixPalette.ink,
          ),
        ),
      ],
    ),
  );
}

class Reading {
  const Reading(this.name, this.value, this.status, this.icon);
  final String name, value, status;
  final IconData icon;
}

List<Reading> readingsFor(Scenario s) => [
  Reading(
    'Accelerometer',
    s.motion == 'High' ? '1.8 m/s²' : '0.2 m/s²',
    '${s.activity} detected',
    Icons.directions_run,
  ),
  Reading(
    'GPS',
    s.activity == 'Stationary' ? 'Location steady' : 'Tracking active',
    'Location available',
    Icons.location_on,
  ),
  Reading(
    'Noise level',
    s.environment == 'Noisy' ? '72 dB' : 'Quiet · 32 dB',
    'Ambient level normal',
    Icons.graphic_eq,
  ),
  Reading(
    'Battery',
    '${s.battery}%',
    s.battery <= 25 ? 'Power constrained' : 'Healthy reserve',
    Icons.battery_std,
  ),
  Reading(
    'Network',
    s.network,
    'Connection available',
    Icons.signal_cellular_alt,
  ),
  Reading('Nearby devices', '2', 'Trusted devices detected', Icons.people),
];

List<Widget> policyWidgets(
  Scenario s, {
  int batteryThreshold = 25,
  bool quietHoursActive = false,
}) =>
    policyFor(
      s,
      batteryThreshold: batteryThreshold,
      quietHoursActive: quietHoursActive,
    ).take(5).map((p) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(
          p.name,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(p.reason, style: const TextStyle(fontSize: 10)),
        trailing: Text(
          p.next,
          style: const TextStyle(fontSize: 10, color: Color(0xffa64b34)),
        ),
      );
    }).toList();

class SignalRow extends StatelessWidget {
  const SignalRow({required this.reading, super.key});
  final Reading reading;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    dense: true,
    leading: Icon(reading.icon, size: 18, color: const Color(0xffa64b34)),
    title: Text(
      reading.name,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
    subtitle: Text(reading.status, style: const TextStyle(fontSize: 9)),
    trailing: Text(
      reading.value,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

class LiveGaugeCard extends StatelessWidget {
  const LiveGaugeCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.progress,
    required this.detail,
    required this.active,
    super.key,
  });

  final IconData icon;
  final String label, value, detail;
  final double progress;
  final bool active;

  @override
  Widget build(BuildContext context) => Surface(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: const Color(0xffa64b34)),
              const Spacer(),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active
                      ? const Color(0xff22a06b)
                      : const Color(0xffaab4b1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xff706f68),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 220),
            style: const TextStyle(
              fontSize: 18,
              color: Color(0xff252b29),
              fontWeight: FontWeight.w800,
            ),
            child: Text(value),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 300),
              tween: Tween(begin: 0, end: progress.clamp(0, 1)),
              builder: (context, value, child) => LinearProgressIndicator(
                value: value,
                minHeight: 5,
                color: const Color(0xffa64b34),
                backgroundColor: const Color(0xffdfd6c9),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 9, color: Colors.black54),
          ),
        ],
      ),
    ),
  );
}

class LiveActionRow extends StatelessWidget {
  const LiveActionRow({
    required this.icon,
    required this.title,
    required this.detail,
    required this.active,
    super.key,
  });

  final IconData icon;
  final String title, detail;
  final bool active;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: active ? const Color(0xfff2e6dd) : const Color(0xfff3f0e8),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 19,
            color: active ? const Color(0xffa64b34) : const Color(0xff706f68),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                detail,
                style: const TextStyle(fontSize: 10, color: Colors.black54),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: active ? const Color(0xfff2e6dd) : const Color(0xfff3f0e8),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            active ? 'ACTIVE' : 'WAITING',
            style: TextStyle(
              fontSize: 8,
              fontWeight: FontWeight.w800,
              color: active ? const Color(0xffa64b34) : const Color(0xff706f68),
            ),
          ),
        ),
      ],
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xfff2e6dd),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.auto_awesome, size: 17, color: Color(0xffa64b34)),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: Color(0xff225c56)),
          ),
        ),
      ],
    ),
  );
}

String speedLabel(double motionMagnitude) {
  if (motionMagnitude < 8) return 'Stable';
  if (motionMagnitude < 18) return 'Light movement';
  return 'Active movement';
}
