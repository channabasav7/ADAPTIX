import 'package:flutter/material.dart';

import '../widgets/common_widgets.dart';

class TimelineView extends StatefulWidget {
  const TimelineView({required this.events, required this.onClear, super.key});
  final List<String> events;

  final VoidCallback onClear;

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.events
        .where((event) => event.toLowerCase().contains(query.toLowerCase()))
        .toList();
    return StackLayout(
      children: [
        const Notice(
          'Events are stored locally on this device. Simulated scenarios are labeled separately from live sensor events.',
        ),
        Surface(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${filtered.length} events',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: widget.events.isEmpty
                          ? null
                          : () => _confirmClear(context),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Clear'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Filter events',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (value) => setState(() => query = value),
                ),
                const SizedBox(height: 10),
                if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No matching events yet. Start live analysis to record activity.',
                      ),
                    ),
                  )
                else
                  ...filtered.map((event) {
                    final parts = event.split(' | ');
                    final timestamp = parts.length > 1 ? parts.first : '';
                    final message = parts.length > 1
                        ? parts.skip(1).join(' | ')
                        : event;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.circle,
                        size: 10,
                        color: Color(0xffa64b34),
                      ),
                      title: Text(
                        message,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        DateTime.tryParse(timestamp)?.toLocal().toString() ??
                            'Session event',
                        style: const TextStyle(fontSize: 11),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete local data?'),
        content: const Text(
          'This removes event history, analytics, custom scenarios, learned corrections, and selected priority contacts and apps from this device.',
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
    if (confirmed == true) widget.onClear();
  }
}
