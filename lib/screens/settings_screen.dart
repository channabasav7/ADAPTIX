import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/context_models.dart';
import '../widgets/common_widgets.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({
    required this.settings,
    required this.permissionSummary,
    required this.feedback,
    required this.onChanged,
    required this.onClearData,
    required this.onExport,
    required this.onNavigate,
    required this.liveMode,
    required this.canCalibrateNoise,
    required this.noiseDb,
    required this.onCalibrateNoise,
    required this.onTestHaptics,
    required this.onAutomaticFlashlightChanged,
    required this.demoMode,
    required this.notificationAccessEnabled,
    required this.priorityApps,
    required this.onPickPriorityContact,
    required this.onPickEmergencyContact,
    required this.onLoadPriorityApps,
    required this.onOpenNotificationAccessSettings,
    required this.onShowWalkthrough,
    super.key,
  });

  final UserSettings settings;
  final String permissionSummary;
  final String feedback;
  final VoidCallback onChanged;
  final VoidCallback onClearData;
  final VoidCallback onExport;
  final ValueChanged<Screen> onNavigate;
  final bool liveMode;
  final bool canCalibrateNoise;
  final double noiseDb;
  final ValueChanged<double> onCalibrateNoise;
  final VoidCallback onTestHaptics;
  final ValueChanged<bool> onAutomaticFlashlightChanged;
  final bool demoMode;
  final bool notificationAccessEnabled;
  final List<PriorityApp> priorityApps;
  final Future<PriorityContact?> Function() onPickPriorityContact;
  final Future<EmergencyContact?> Function() onPickEmergencyContact;
  final Future<List<PriorityApp>> Function() onLoadPriorityApps;
  final VoidCallback onOpenNotificationAccessSettings;
  final VoidCallback onShowWalkthrough;

  Future<void> _pickTime(BuildContext context, bool start) async {
    final current = start ? settings.quietHoursStart : settings.quietHoursEnd;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    if (start) {
      settings.quietHoursStart = minutes;
    } else {
      settings.quietHoursEnd = minutes;
    }
    onChanged();
  }

  Future<void> _calibrateNoise(BuildContext context) async {
    final controller = TextEditingController(text: noiseDb.toStringAsFixed(0));
    final reference = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Calibrate microphone level'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Place the phone beside a sound-level meter in a steady environment, then enter its reading. This single-point adjustment is approximate; phone microphones are not certified sound meters.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Reference reading (dB)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = double.tryParse(controller.text);
              if (value != null && value >= 30 && value <= 120) {
                Navigator.pop(context, value);
              }
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reference != null) onCalibrateNoise(reference);
  }

  Future<void> _pickPriorityContacts(BuildContext context) async {
    final selected = Set<String>.from(settings.priorityContactNames);
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Choose priority contacts'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Choose contacts one at a time. Android shares only the contact you select.',
                ),
                const SizedBox(height: 12),
                if (selected.isEmpty)
                  const Text('No priority contacts selected.')
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: selected
                        .map(
                          (name) => InputChip(
                            label: Text(name),
                            onDeleted: () =>
                                setDialogState(() => selected.remove(name)),
                          ),
                        )
                        .toList(),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final contact = await onPickPriorityContact();
                    if (contact != null) {
                      setDialogState(() => selected.add(contact.name));
                    }
                  },
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Add from contacts'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      settings.priorityContactNames = result.toList();
      onChanged();
    }
  }

  Future<void> _pickEmergencyContact(BuildContext context) async {
    final result = await onPickEmergencyContact();
    if (!context.mounted || result == null) return;
    settings.emergencyContactId = result.id;
    settings.emergencyContactName = result.name;
    settings.emergencyPhoneNumber = result.phoneNumber;
    onChanged();
  }

  Future<void> _pickPriorityApps(BuildContext context) async {
    final apps = await onLoadPriorityApps();
    if (!context.mounted || apps.isEmpty) return;
    final selected = Set<String>.from(settings.priorityAppPackages);
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Choose priority apps'),
          content: SizedBox(
            width: 420,
            height: 420,
            child: ListView(
              children: apps
                  .map(
                    (app) => CheckboxListTile(
                      value: selected.contains(app.packageName),
                      title: Text(app.label),
                      onChanged: (checked) => setDialogState(() {
                        if (checked == true) {
                          selected.add(app.packageName);
                        } else {
                          selected.remove(app.packageName);
                        }
                      }),
                    ),
                  )
                  .toList(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      settings.priorityAppPackages = result.toList();
      onChanged();
    }
  }

  String _priorityContactSummary() {
    return settings.priorityContactNames.isEmpty
        ? 'No priority contacts selected'
        : settings.priorityContactNames.join(', ');
  }

  String _priorityAppSummary() {
    final selected = priorityApps
        .where((app) => settings.priorityAppPackages.contains(app.packageName))
        .map((app) => app.label)
        .toList();
    return selected.isEmpty
        ? '${settings.priorityAppPackages.length} selected'
        : selected.join(', ');
  }

  String _emergencyContactSummary() {
    final name = settings.emergencyContactName;
    final number = settings.emergencyPhoneNumber;
    return name == null || number == null
        ? 'No emergency contact selected'
        : '$name · $number';
  }

  @override
  Widget build(BuildContext context) => StackLayout(
    children: [
      if (feedback.isNotEmpty) Notice(feedback),
      Surface(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('CUSTOM RULES'),
              const SizedBox(height: 8),
              Text(
                'Low battery threshold · ${settings.batteryThreshold}%',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Slider(
                value: settings.batteryThreshold.toDouble(),
                min: 10,
                max: 50,
                divisions: 8,
                label: '${settings.batteryThreshold}%',
                onChanged: (value) {
                  settings.batteryThreshold = value.round();
                  onChanged();
                },
              ),
              Text(
                'Noise trigger threshold · ${settings.noiseThreshold} dB estimated',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Slider(
                value: settings.noiseThreshold.toDouble(),
                min: 50,
                max: 100,
                divisions: 10,
                label: '${settings.noiseThreshold} dB',
                onChanged: (value) {
                  settings.noiseThreshold = value.round();
                  onChanged();
                },
              ),
              OutlinedButton.icon(
                onPressed: canCalibrateNoise
                    ? () => _calibrateNoise(context)
                    : null,
                icon: const Icon(Icons.tune),
                label: Text(
                  canCalibrateNoise
                      ? 'Calibrate with reference meter'
                      : 'Start live analysis and allow microphone',
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'On-device speech detection is available on Android and iOS; Windows shows noise only. Audio is not saved. Noise readings are approximate, not certified dB(A).',
                  style: TextStyle(fontSize: 12),
                ),
              ),
              Text(
                'Android alert volume target · ${settings.noisyVolumeTarget}%',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Slider(
                value: settings.noisyVolumeTarget.toDouble(),
                min: 30,
                max: 80,
                divisions: 10,
                label: '${settings.noisyVolumeTarget}%',
                onChanged: (value) {
                  settings.noisyVolumeTarget = value.round();
                  onChanged();
                },
              ),
              const Text(
                'System volume changes are only supported on Android. iOS and Windows will not have their system volume changed.',
                style: TextStyle(fontSize: 12),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Focus mode'),
                subtitle: const Text(
                  'Choose Focus during daytime or Night focus between 9 PM and 7 AM. This adjusts Adaptix policy only.',
                ),
                value: settings.focusModeEnabled,
                onChanged: (value) {
                  settings.focusModeEnabled = value;
                  onChanged();
                },
              ),
            ],
          ),
        ),
      ),
      Surface(
        child: Column(
          children: [
            SwitchListTile(
              title: const Text('Vibration / haptic cue'),
              subtitle: Text(
                defaultTargetPlatform == TargetPlatform.windows
                    ? 'Haptic feedback is unavailable on Windows.'
                    : 'Give a short vibration when noise first crosses your threshold.',
              ),
              value: settings.hapticsEnabled,
              onChanged: defaultTargetPlatform == TargetPlatform.windows
                  ? null
                  : (value) {
                      settings.hapticsEnabled = value;
                      onChanged();
                    },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: defaultTargetPlatform == TargetPlatform.windows
                      ? null
                      : onTestHaptics,
                  icon: const Icon(Icons.vibration),
                  label: const Text('Test vibration'),
                ),
              ),
            ),
            SwitchListTile(
              title: const Text('Save event history'),
              subtitle: const Text(
                'Keep context and policy events on this device.',
              ),
              value: settings.saveHistory,
              onChanged: (value) {
                settings.saveHistory = value;
                onChanged();
              },
            ),
            SwitchListTile(
              title: const Text('Record analytics'),
              subtitle: const Text(
                'Store a sensor snapshot every 15 seconds during live analysis.',
              ),
              value: settings.recordAnalytics,
              onChanged: (value) {
                settings.recordAnalytics = value;
                onChanged();
              },
            ),
          ],
        ),
      ),
      Surface(
        child: Column(
          children: [
            SwitchListTile(
              title: const Text('Scheduled quiet hours'),
              subtitle: const Text(
                'Apply an in-app quiet policy on a daily schedule.',
              ),
              value: settings.quietHoursEnabled,
              onChanged: (value) {
                settings.quietHoursEnabled = value;
                onChanged();
              },
            ),
            if (settings.quietHoursEnabled)
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _pickTime(context, true),
                      icon: const Icon(Icons.nights_stay_outlined),
                      label: Text(
                        'Start ${_formatTime(settings.quietHoursStart, context)}',
                      ),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _pickTime(context, false),
                      icon: const Icon(Icons.wb_sunny_outlined),
                      label: Text(
                        'End ${_formatTime(settings.quietHoursEnd, context)}',
                      ),
                    ),
                  ),
                ],
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text(
                'Schedules are evaluated while Adaptix is open; they do not enable system Do Not Disturb.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      SectionCard(
        title: 'Privacy & local data',
        subtitle: 'Sensor readings and history stay on this device.',
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Automatic flashlight in darkness'),
            subtitle: const Text(
              'When enabled, live analysis turns the flashlight on at 1 lux or darker and off above 3 lux. Requires camera access, a flash, and an ambient-light sensor.',
            ),
            value: settings.automaticFlashlightEnabled,
            onChanged: onAutomaticFlashlightChanged,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Current access'),
            subtitle: Text(permissionSummary),
            trailing: TextButton(
              onPressed: openAppSettings,
              child: const Text('App settings'),
            ),
          ),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: onExport,
                icon: const Icon(Icons.ios_share),
                label: const Text('Export analytics CSV'),
              ),
              OutlinedButton.icon(
                onPressed: () => _confirmDelete(context),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete local data'),
              ),
            ],
          ),
        ],
      ),
      if (defaultTargetPlatform == TargetPlatform.android)
        SectionCard(
          title: 'Low heart-rate call',
          subtitle: 'Open the dialer once when a connected watch reports 60 bpm or lower.',
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Emergency contact'),
              subtitle: Text(_emergencyContactSummary()),
              trailing: Wrap(
                spacing: 4,
                children: [
                  if (settings.emergencyPhoneNumber != null)
                    IconButton(
                      tooltip: 'Clear emergency contact',
                      onPressed: () {
                        settings.emergencyContactId = null;
                        settings.emergencyContactName = null;
                        settings.emergencyPhoneNumber = null;
                        onChanged();
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  OutlinedButton(
                    onPressed: () => _pickEmergencyContact(context),
                    child: const Text('Choose'),
                  ),
                ],
              ),
            ),
            const Text(
              'When this screen is monitoring a connected watch, a low reading opens the phone dialer with the selected contact. You must confirm the call. A low heart rate may not be an emergency; this feature is not a medical device.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      if (defaultTargetPlatform == TargetPlatform.android && demoMode)
        const SectionCard(
          title: 'Priority contacts and apps',
          subtitle: 'Unavailable in the demo build',
          children: [
            Text(
              'This build does not include notification-listener access. Automatic alert-volume prioritization for selected apps and callers is unavailable. General live volume adaptation remains available.',
            ),
          ],
        ),
      if (defaultTargetPlatform == TargetPlatform.android && !demoMode)
        SectionCard(
          title: 'Priority contacts and apps',
          subtitle:
              'Choose which alerts may temporarily use a louder system stream.',
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Android notification access can expose notification content from every app. Adaptix checks alerts on-device to match selected apps and display names in incoming-call notifications; content is not saved. Android exposes global ring and notification volumes, not per-app channels; a matching alert may start before its volume is raised, so this is best-effort.',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Priority contacts'),
              subtitle: Text('${_priorityContactSummary()} · device only'),
              trailing: OutlinedButton(
                onPressed: () => _pickPriorityContacts(context),
                child: const Text('Choose'),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Priority apps'),
              subtitle: Text(_priorityAppSummary()),
              trailing: OutlinedButton(
                onPressed: () => _pickPriorityApps(context),
                child: const Text('Choose'),
              ),
            ),
            Text(
              'Priority alert volume target · ${settings.priorityVolumeTarget}%',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Slider(
              value: settings.priorityVolumeTarget.toDouble(),
              min: 50,
              max: 100,
              divisions: 10,
              label: '${settings.priorityVolumeTarget}%',
              onChanged: (value) {
                settings.priorityVolumeTarget = value.round();
                onChanged();
              },
            ),
            Text(
              notificationAccessEnabled ? 'Notification access is enabled.' : 'Enable notification access in Android settings to activate selected app/contact rules.',
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onOpenNotificationAccessSettings,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Manage notification access'),
            ),
          ],
        ),
      SectionCard(
        title: 'Explore Adaptix',
        subtitle: 'Live measurements and test scenarios remain separate.',
        children: [
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Replay the field guide'),
            subtitle: const Text(
              'A quick tour of sensors, policies, and privacy.',
            ),
            onTap: onShowWalkthrough,
          ),
          ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: const Text('Scenario lab'),
            subtitle: const Text('Test built-in and custom conditions.'),
            onTap: () => onNavigate(Screen.simulation),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Event history'),
            onTap: () => onNavigate(Screen.timeline),
          ),
          ListTile(
            leading: const Icon(Icons.insights),
            title: const Text('Measured analytics'),
            onTap: () => onNavigate(Screen.analytics),
          ),
        ],
      ),
    ],
  );

  String _formatTime(int minutes, BuildContext context) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete local data?'),
        content: const Text(
          'This removes saved events, analytics, custom scenarios, learned corrections, and selected priority contacts and apps.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) onClearData();
  }
}
