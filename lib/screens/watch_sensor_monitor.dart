import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/watch_sensor_readings.dart';

class WatchSensorMonitor extends StatefulWidget {
  const WatchSensorMonitor({required this.onLowHeartRate, super.key});

  final ValueChanged<int> onLowHeartRate;

  @override
  State<WatchSensorMonitor> createState() => _WatchSensorMonitorState();
}

class _WatchSensorMonitorState extends State<WatchSensorMonitor> {
  static const _methodChannel = MethodChannel('contextos/watch_ble');
  static const _eventChannel = EventChannel('contextos/watch_ble_events');

  StreamSubscription<dynamic>? _eventSubscription;
  final Map<String, _WatchDevice> _devices = {};
  String _status =
      'Connect to a watch that exposes standard Bluetooth health services.';
  String? _connectedName;
  bool _scanning = false;
  bool _connecting = false;
  bool _connected = false;
  bool _heartRateAvailable = false;
  bool _oxygenAvailable = false;
  int? _heartRate;
  final _lowHeartRateTracker = LowHeartRateEpisodeTracker();
  double? _oxygen;
  DateTime? _lastReading;

  @override
  void initState() {
    super.initState();
    _eventSubscription = _eventChannel.receiveBroadcastStream().listen(
      _handleEvent,
      onError: (Object error) {
        if (mounted) setState(() => _status = 'Bluetooth error: $error');
      },
    );
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    unawaited(_methodChannel.invokeMethod<void>('disconnectWatch'));
    super.dispose();
  }

  void _handleEvent(dynamic event) {
    if (event is! Map) return;
    final type = event['type'];
    if (!mounted) return;
    setState(() {
      switch (type) {
        case 'device':
          final id = event['id'] as String?;
          if (id != null && id.isNotEmpty) {
            _devices[id] = _WatchDevice(
              id: id,
              name: (event['name'] as String?) ?? 'Unknown device',
              rssi: (event['rssi'] as num?)?.toInt() ?? 0,
              paired: event['paired'] == true,
            );
          }
        case 'scanComplete':
          _scanning = false;
          _status = _devices.isEmpty
              ? 'No nearby Bluetooth devices found. Keep the watch awake and try again.'
              : 'Select your watch to check for standard sensor services.';
        case 'connected':
          _scanning = false;
          _connecting = false;
          _connected = true;
          _lowHeartRateTracker.reset();
          _connectedName = event['name'] as String?;
          _status = 'Connected. Checking supported sensor services…';
        case 'services':
          _heartRateAvailable = event['heartRate'] == true;
          _oxygenAvailable = event['oxygen'] == true;
          _status = _heartRateAvailable || _oxygenAvailable
              ? 'Live service found. Waiting for the watch to send a reading.'
              : 'Connected, but no standard heart-rate or oxygen service was found. Fire-Boltt would need to provide an official SDK/API for this model.';
        case 'reading':
          final value = event['value'];
          if (value is! List) return;
          final bytes = value
              .whereType<num>()
              .map((item) => item.toInt())
              .toList();
          if (event['kind'] == 'heartRate') {
            _heartRate = parseHeartRateMeasurement(bytes);
            final reading = _heartRate;
            if (reading != null &&
                _lowHeartRateTracker.shouldTrigger(reading)) {
              widget.onLowHeartRate(reading);
            }
          } else if (event['kind'] == 'oxygen') {
            _oxygen = parsePulseOximeterMeasurement(bytes);
          }
          _lastReading = DateTime.now();
        case 'disconnected':
          _connected = false;
          _connecting = false;
          _lowHeartRateTracker.reset();
          _connectedName = null;
          _heartRateAvailable = false;
          _oxygenAvailable = false;
          _status = 'Watch disconnected.';
        case 'error':
          _scanning = false;
          _connecting = false;
          _status =
              (event['message'] as String?) ?? 'Bluetooth operation failed.';
      }
    });
  }

  Future<void> _scan() async {
    if (!Platform.isAndroid) {
      setState(
        () => _status = 'Direct watch monitoring is currently Android-only.',
      );
      return;
    }
    setState(() {
      _devices.clear();
      _scanning = true;
      _status = 'Requesting Bluetooth permission…';
    });
    try {
      final permissions = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
      ].request();
      if (permissions.values.any((status) => !status.isGranted)) {
        setState(() {
          _scanning = false;
          _status = 'Bluetooth permission is required. Allow Nearby devices access in Android settings.';
        });
        return;
      }
      setState(() => _status = 'Scanning for nearby watches…');
      await _methodChannel.invokeMethod<void>('startWatchScan');
    } on PlatformException catch (error) {
      setState(() {
        _scanning = false;
        _status = 'Could not scan for watches: ${error.message ?? error.code}';
      });
    } catch (error) {
      setState(() {
        _scanning = false;
        _status = 'Could not scan for watches: $error';
      });
    }
  }

  Future<void> _connect(_WatchDevice device) async {
    setState(() {
      _scanning = false;
      _connecting = true;
      _status = 'Connecting to ${device.name}…';
      _connectedName = device.name;
      _heartRate = null;
      _oxygen = null;
      _lastReading = null;
    });
    try {
      await _methodChannel.invokeMethod<void>('connectWatch', {
        'id': device.id,
      });
    } on PlatformException catch (error) {
      setState(() {
        _connecting = false;
        _status = 'Could not connect: ${error.message ?? error.code}';
      });
    } catch (error) {
      setState(() {
        _connecting = false;
        _status = 'Could not connect: $error';
      });
    }
  }

  Future<void> _disconnect() async {
    try {
      await _methodChannel.invokeMethod<void>('disconnectWatch');
      if (mounted) {
        setState(() {
          _connected = false;
          _connecting = false;
          _connectedName = null;
          _heartRateAvailable = false;
          _oxygenAvailable = false;
          _status = 'Watch disconnected.';
        });
      }
    } on PlatformException catch (error) {
      setState(
        () => _status = 'Could not disconnect: ${error.message ?? error.code}',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: const Color(0xfffbf9f4),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xffd9d2c7)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'LIVE WATCH SENSORS',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
              color: Color(0xffa64b34),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _connectedName == null
                ? 'Heart rate & blood oxygen'
                : '$_connectedName',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(_status, style: const TextStyle(color: Color(0xff706f68))),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _scanning || _connecting ? null : _scan,
                icon: Icon(
                  _scanning ? Icons.bluetooth_searching : Icons.search,
                ),
                label: Text(_scanning ? 'Scanning…' : 'Scan for watch'),
              ),
              if (_connected || _connecting)
                OutlinedButton.icon(
                  onPressed: _connecting ? null : _disconnect,
                  icon: const Icon(Icons.bluetooth_disabled),
                  label: const Text('Disconnect'),
                ),
            ],
          ),
          if (_devices.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...(_devices.values.toList()..sort((first, second) {
                  if (first.paired == second.paired) return 0;
                  return first.paired ? -1 : 1;
                }))
                .map(
                  (device) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.watch),
                    title: Text(device.name),
                    subtitle: Text(
                      device.paired
                          ? 'Paired · ${device.id}'
                          : '${device.id} · ${device.rssi} dBm',
                    ),
                    trailing: TextButton(
                      onPressed: _connecting ? null : () => _connect(device),
                      child: const Text('Connect'),
                    ),
                  ),
                ),
          ],
          if (_connected || _connecting) ...[
            const Divider(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final heartRate = _Reading(
                  label: 'Heart rate',
                  value: _heartRateAvailable
                      ? _heartRate == null
                            ? 'Waiting…'
                            : '$_heartRate bpm'
                      : 'Not available',
                );
                final oxygen = _Reading(
                  label: 'Blood oxygen',
                  value: _oxygenAvailable
                      ? _oxygen == null
                            ? 'Waiting…'
                            : '${_oxygen!.toStringAsFixed(1)}%'
                      : 'Not available',
                );
                if (constraints.maxWidth < 360) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [heartRate, const SizedBox(height: 12), oxygen],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: heartRate),
                    Expanded(child: oxygen),
                  ],
                );
              },
            ),
            if (_lastReading != null) ...[
              const SizedBox(height: 8),
              Text(
                'Updated ${TimeOfDay.fromDateTime(_lastReading!).format(context)}',
                style: const TextStyle(fontSize: 12, color: Color(0xff706f68)),
              ),
            ],
          ],
          const SizedBox(height: 10),
          const Text(
            'Requires standard Bluetooth sensor services. Readings are for wellness, not medical use. Connecting may interrupt the Da Fit connection.',
            style: TextStyle(fontSize: 11, color: Color(0xff706f68)),
          ),
        ],
      ),
    ),
  );
}

class _WatchDevice {
  const _WatchDevice({
    required this.id,
    required this.name,
    required this.rssi,
    required this.paired,
  });

  final String id;
  final String name;
  final int rssi;
  final bool paired;
}

class _Reading extends StatelessWidget {
  const _Reading({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: Color(0xff706f68))),
      const SizedBox(height: 4),
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
      ),
    ],
  );
}
