enum Screen {
  overview,
  sensors,
  classification,
  policy,
  adaptive,
  resources,
  simulation,
  timeline,
  analytics,
  settings,
}

class Scenario {
  const Scenario(
    this.id,
    this.name,
    this.activity,
    this.environment,
    this.battery,
    this.network,
    this.motion,
    this.confidence,
    this.description,
  );
  final String id, name, activity, environment, network, motion, description;
  final int battery, confidence;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'activity': activity,
    'environment': environment,
    'battery': battery,
    'network': network,
    'motion': motion,
    'confidence': confidence,
    'description': description,
  };

  factory Scenario.fromJson(Map<String, dynamic> json) => Scenario(
    json['id'] as String,
    json['name'] as String,
    json['activity'] as String,
    json['environment'] as String,
    json['battery'] as int,
    json['network'] as String,
    json['motion'] as String,
    json['confidence'] as int,
    json['description'] as String,
  );
}

class PriorityContact {
  const PriorityContact({required this.id, required this.name});
  final String id;
  final String name;
}

class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.name,
    required this.phoneNumber,
  });

  final String id;
  final String name;
  final String phoneNumber;
}

class PriorityApp {
  const PriorityApp({required this.packageName, required this.label});
  final String packageName;
  final String label;
}

const scenarios = <Scenario>[
  Scenario(
    'walking',
    'Walking · Noisy · Low battery',
    'Walking',
    'Noisy',
    12,
    '5G',
    'High',
    91,
    'Movement and ambient noise detected while battery reserves are low.',
  ),
  Scenario(
    'running',
    'Running · Active movement',
    'Running',
    'Outdoor',
    70,
    '5G',
    'High',
    82,
    'Sustained movement at a running pace.',
  ),
  Scenario(
    'focus',
    'Focus · Quiet work',
    'Focus',
    'Quiet',
    80,
    'Wi-Fi',
    'Low',
    90,
    'User-selected focus context; low-priority activity is deferred by policy.',
  ),
  Scenario(
    'night_focus',
    'Night focus · Quiet hours',
    'Focus',
    'Quiet',
    40,
    'Wi-Fi',
    'Low',
    90,
    'User-selected focus context during local nighttime hours.',
  ),
  Scenario(
    'stationary',
    'Stationary · Quiet · Full battery',
    'Stationary',
    'Quiet',
    80,
    'Wi-Fi',
    'Low',
    96,
    'A stable, quiet setting with healthy battery and trusted Wi-Fi.',
  ),
  Scenario(
    'driving',
    'Driving · Noisy · 40% battery',
    'Driving',
    'Noisy',
    40,
    '5G',
    'High',
    94,
    'Fast movement and road noise raise navigation and alert priority.',
  ),
  Scenario(
    'gaming',
    'Gaming · High temperature · 20% battery',
    'Gaming',
    'High temperature',
    20,
    'Wi-Fi',
    'High',
    89,
    'An active foreground game is running with elevated device temperature.',
  ),
  Scenario(
    'charging',
    'Charging · Wi-Fi · 90% battery',
    'Charging',
    'Quiet',
    90,
    'Wi-Fi',
    'Low',
    98,
    'Stable power and Wi-Fi allow deferred maintenance to resume.',
  ),
  Scenario(
    'navigation',
    'Navigation · Poor network · 25% battery',
    'Navigation',
    'Outdoor',
    25,
    'Poor network',
    'Medium',
    92,
    'Route guidance stays prioritized while unreliable sync is held back.',
  ),
];

Scenario scenarioById(String id, [List<Scenario> additional = const []]) =>
    [...scenarios, ...additional].firstWhere((s) => s.id == id);

String classifyActivity({
  required bool motionSensorAvailable,
  required double speedMps,
  required double motionMagnitude,
  bool focusMode = false,
  DateTime? now,
}) {
  if (focusMode) {
    final hour = (now ?? DateTime.now()).hour;
    return hour >= 21 || hour < 7 ? 'night_focus' : 'focus';
  }
  if (motionSensorAvailable && speedMps >= 4.5) return 'driving';
  if (motionSensorAvailable && speedMps >= 1.8) return 'running';
  if (motionSensorAvailable && motionMagnitude >= 24) return 'running';
  if (motionSensorAvailable && motionMagnitude < 18) return 'stationary';
  return 'walking';
}

int activityConfidence({
  required String activity,
  required bool motionSensorAvailable,
  required double speedMps,
  required double motionMagnitude,
  bool focusMode = false,
}) {
  if (focusMode) return 95;
  if (!motionSensorAvailable) return 35;
  return switch (activity) {
    'driving' => speedMps >= 6 ? 92 : 75,
    'running' =>
      speedMps >= 1.8 && speedMps < 4.5 && motionMagnitude >= 18 ? 90 : 68,
    'stationary' => speedMps < 0.6 && motionMagnitude < 18 ? 90 : 65,
    _ => motionMagnitude >= 18 ? 82 : 70,
  };
}

class ActivityClassifier {
  String? _stableActivity;
  String? _pendingActivity;
  int _pendingSamples = 0;

  String update({
    required bool motionSensorAvailable,
    required double speedMps,
    required double motionMagnitude,
    bool focusMode = false,
    DateTime? now,
  }) {
    final candidate = classifyActivity(
      motionSensorAvailable: motionSensorAvailable,
      speedMps: speedMps,
      motionMagnitude: motionMagnitude,
      focusMode: focusMode,
      now: now,
    );
    if (focusMode) {
      _stableActivity = candidate;
      _pendingActivity = null;
      _pendingSamples = 0;
      return candidate;
    }
    if (_stableActivity == null || candidate == _stableActivity) {
      _stableActivity = candidate;
      _pendingActivity = null;
      _pendingSamples = 0;
      return candidate;
    }
    if (_pendingActivity == candidate) {
      _pendingSamples++;
    } else {
      _pendingActivity = candidate;
      _pendingSamples = 1;
    }
    if (_pendingSamples >= 3) {
      _stableActivity = candidate;
      _pendingActivity = null;
      _pendingSamples = 0;
    }
    return _stableActivity!;
  }

  void reset() {
    _stableActivity = null;
    _pendingActivity = null;
    _pendingSamples = 0;
  }
}

class BatteryResponse {
  const BatteryResponse({
    required this.lowBattery,
    required this.brightnessTarget,
    required this.allowAutomaticFlashlight,
    required this.allowNoiseVolumeBoost,
  });

  final bool lowBattery;
  final double? brightnessTarget;
  final bool allowAutomaticFlashlight;
  final bool allowNoiseVolumeBoost;
}

BatteryResponse batteryResponseFor({
  required int batteryLevel,
  required int batteryThreshold,
  required double ambientLightLux,
  required bool lightSensorAvailable,
}) {
  final lowBattery = batteryLevel <= batteryThreshold;
  final double? brightnessTarget;
  if (lowBattery) {
    brightnessTarget = lightSensorAvailable && ambientLightLux < 50
        ? 0.22
        : 0.38;
  } else if (lightSensorAvailable) {
    brightnessTarget = 0.18 + (ambientLightLux / 1000).clamp(0, 1) * 0.82;
  } else {
    brightnessTarget = null;
  }

  return BatteryResponse(
    lowBattery: lowBattery,
    brightnessTarget: brightnessTarget,
    allowAutomaticFlashlight: !lowBattery,
    allowNoiseVolumeBoost: !lowBattery,
  );
}

Duration motionSamplingPeriodForBattery({
  required int batteryLevel,
  required int batteryThreshold,
}) => Duration(milliseconds: batteryLevel <= batteryThreshold ? 1000 : 200);

Scenario scenarioFromSignals({
  required Scenario base,
  required int battery,
  required double noiseDb,
  required double speedMps,
  required double motionMagnitude,
  required int noiseThreshold,
  bool focusMode = false,
  DateTime? now,
}) {
  final activity = classifyActivity(
    motionSensorAvailable: true,
    speedMps: speedMps,
    motionMagnitude: motionMagnitude,
    focusMode: focusMode,
    now: now,
  );
  final confidence = activityConfidence(
    activity: activity,
    motionSensorAvailable: true,
    speedMps: speedMps,
    motionMagnitude: motionMagnitude,
    focusMode: focusMode,
  );
  final environment = noiseDb >= noiseThreshold ? 'Noisy' : 'Quiet';
  final name = switch (activity) {
    'night_focus' => 'Night focus',
    'focus' => 'Focus',
    'running' => 'Running',
    'driving' => 'Driving',
    'stationary' => 'Stationary',
    _ => 'Walking',
  };
  return Scenario(
    activity,
    '$name · ${environment.toLowerCase()} · $battery% battery',
    name,
    environment,
    battery,
    base.network,
    motionMagnitude < 18 ? 'Low' : 'High',
    confidence,
    'Simulated from battery, noise, speed, and acceleration inputs.',
  );
}

class UserSettings {
  int batteryThreshold = 25;
  int noiseThreshold = 70;
  int noisyVolumeTarget = 70;
  int priorityVolumeTarget = 85;
  List<String> priorityContactIds = [];
  List<String> priorityAppPackages = [];
  String? emergencyContactId;
  String? emergencyContactName;
  String? emergencyPhoneNumber;
  double noiseCalibrationOffset = 100;
  bool hapticsEnabled = true;
  bool automaticFlashlightEnabled = false;
  bool focusModeEnabled = false;
  bool saveHistory = true;
  bool recordAnalytics = true;
  bool quietHoursEnabled = false;
  int quietHoursStart = 22 * 60;
  int quietHoursEnd = 7 * 60;
  bool quietHoursActive = false;

  Map<String, Object?> toJson() => {
    'batteryThreshold': batteryThreshold,
    'noiseThreshold': noiseThreshold,
    'noisyVolumeTarget': noisyVolumeTarget,
    'priorityVolumeTarget': priorityVolumeTarget,
    'priorityContactIds': priorityContactIds,
    'priorityAppPackages': priorityAppPackages,
    'emergencyContactId': emergencyContactId,
    'emergencyContactName': emergencyContactName,
    'emergencyPhoneNumber': emergencyPhoneNumber,
    'noiseCalibrationOffset': noiseCalibrationOffset,
    'hapticsEnabled': hapticsEnabled,
    'automaticFlashlightEnabled': automaticFlashlightEnabled,
    'focusModeEnabled': focusModeEnabled,
    'saveHistory': saveHistory,
    'recordAnalytics': recordAnalytics,
    'quietHoursEnabled': quietHoursEnabled,
    'quietHoursStart': quietHoursStart,
    'quietHoursEnd': quietHoursEnd,
  };

  void updateFromJson(Map<String, dynamic> json) {
    batteryThreshold = (json['batteryThreshold'] as int?) ?? batteryThreshold;
    noiseThreshold = (json['noiseThreshold'] as int?) ?? noiseThreshold;
    noisyVolumeTarget =
        (json['noisyVolumeTarget'] as int?) ?? noisyVolumeTarget;
    priorityVolumeTarget =
        (json['priorityVolumeTarget'] as int?) ?? priorityVolumeTarget;
    priorityContactIds = List<String>.from(
      json['priorityContactIds'] as List<dynamic>? ?? priorityContactIds,
    );
    priorityAppPackages = List<String>.from(
      json['priorityAppPackages'] as List<dynamic>? ?? priorityAppPackages,
    );
    emergencyContactId = json['emergencyContactId'] as String?;
    emergencyContactName = json['emergencyContactName'] as String?;
    emergencyPhoneNumber = json['emergencyPhoneNumber'] as String?;
    noiseCalibrationOffset =
        (json['noiseCalibrationOffset'] as num?)?.toDouble() ??
        noiseCalibrationOffset;
    hapticsEnabled = (json['hapticsEnabled'] as bool?) ?? hapticsEnabled;
    automaticFlashlightEnabled =
        (json['automaticFlashlightEnabled'] as bool?) ??
        automaticFlashlightEnabled;
    focusModeEnabled = (json['focusModeEnabled'] as bool?) ?? focusModeEnabled;
    saveHistory = (json['saveHistory'] as bool?) ?? saveHistory;
    recordAnalytics = (json['recordAnalytics'] as bool?) ?? recordAnalytics;
    quietHoursEnabled =
        (json['quietHoursEnabled'] as bool?) ?? quietHoursEnabled;
    quietHoursStart = (json['quietHoursStart'] as int?) ?? quietHoursStart;
    quietHoursEnd = (json['quietHoursEnd'] as int?) ?? quietHoursEnd;
  }
}

class AnalyticsSample {
  const AnalyticsSample({
    required this.timestamp,
    required this.context,
    required this.battery,
    required this.network,
    required this.motion,
    required this.noise,
    required this.light,
  });

  final DateTime timestamp;
  final String context;
  final int battery;
  final String network;
  final double? motion;
  final double? noise;
  final double? light;

  Map<String, Object?> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'context': context,
    'battery': battery,
    'network': network,
    'motion': motion,
    'noise': noise,
    'light': light,
  };

  factory AnalyticsSample.fromJson(Map<String, dynamic> json) =>
      AnalyticsSample(
        timestamp: DateTime.parse(json['timestamp'] as String),
        context: json['context'] as String,
        battery: json['battery'] as int,
        network: json['network'] as String,
        motion: (json['motion'] as num?)?.toDouble(),
        noise: (json['noise'] as num?)?.toDouble(),
        light: (json['light'] as num?)?.toDouble(),
      );
}

class BatteryEvaluationSession {
  const BatteryEvaluationSession({
    required this.mode,
    required this.startedAt,
    required this.startBatteryPercent,
    required this.platform,
    this.endedAt,
    this.endBatteryPercent,
  });

  final String mode;
  final DateTime startedAt;
  final int startBatteryPercent;
  final String platform;
  final DateTime? endedAt;
  final int? endBatteryPercent;

  Duration? get duration => endedAt?.difference(startedAt);

  int? get batteryDrop => endBatteryPercent == null
      ? null
      : startBatteryPercent - endBatteryPercent!;

  bool get isUsable {
    final elapsed = duration;
    final drop = batteryDrop;
    return (mode == 'baseline' || mode == 'adaptive') &&
        (platform == 'android' || platform == 'ios') &&
        elapsed != null &&
        elapsed >= const Duration(minutes: 30) &&
        drop != null &&
        drop >= 1 &&
        startBatteryPercent > 0 &&
        startBatteryPercent <= 100 &&
        endBatteryPercent! >= 0 &&
        endBatteryPercent! <= 100;
  }

  double? get dischargePercentPerHour {
    if (!isUsable) return null;
    return batteryDrop! / (duration!.inSeconds / Duration.secondsPerHour);
  }

  BatteryEvaluationSession finish({
    required DateTime endedAt,
    required int endBatteryPercent,
  }) => BatteryEvaluationSession(
    mode: mode,
    startedAt: startedAt,
    startBatteryPercent: startBatteryPercent,
    platform: platform,
    endedAt: endedAt,
    endBatteryPercent: endBatteryPercent,
  );

  Map<String, Object?> toJson() => {
    'mode': mode,
    'startedAt': startedAt.toIso8601String(),
    'startBatteryPercent': startBatteryPercent,
    'platform': platform,
    'endedAt': endedAt?.toIso8601String(),
    'endBatteryPercent': endBatteryPercent,
  };

  factory BatteryEvaluationSession.fromJson(Map<String, dynamic> json) =>
      BatteryEvaluationSession(
        mode: json['mode'] as String,
        startedAt: DateTime.parse(json['startedAt'] as String),
        startBatteryPercent: json['startBatteryPercent'] as int,
        platform: json['platform'] as String,
        endedAt: json['endedAt'] == null
            ? null
            : DateTime.parse(json['endedAt'] as String),
        endBatteryPercent: json['endBatteryPercent'] as int?,
      );
}

class BatteryRuntimeComparison {
  const BatteryRuntimeComparison({
    required this.baselineDischargePercentPerHour,
    required this.adaptiveDischargePercentPerHour,
    required this.estimatedMinutesGained,
  });

  final double baselineDischargePercentPerHour;
  final double adaptiveDischargePercentPerHour;
  final double estimatedMinutesGained;
}

BatteryRuntimeComparison? compareBatteryRuntime({
  required Iterable<BatteryEvaluationSession> sessions,
  required int currentBatteryPercent,
}) {
  if (currentBatteryPercent <= 0 || currentBatteryPercent > 100) return null;
  final usable = sessions.where((session) => session.isUsable).toList()
    ..sort((first, second) => first.endedAt!.compareTo(second.endedAt!));
  final baselines = usable
      .where((session) => session.mode == 'baseline')
      .toList()
      .reversed;
  final adaptives = usable
      .where((session) => session.mode == 'adaptive')
      .toList()
      .reversed;
  for (final baseline in baselines) {
    for (final adaptive in adaptives) {
      if (baseline.platform != adaptive.platform ||
          (baseline.startBatteryPercent - adaptive.startBatteryPercent).abs() >
              10 ||
          baseline.startedAt
                  .difference(adaptive.startedAt)
                  .inMicroseconds
                  .abs() >
              const Duration(days: 14).inMicroseconds) {
        continue;
      }
      final baselineRate = baseline.dischargePercentPerHour!;
      final adaptiveRate = adaptive.dischargePercentPerHour!;
      if (baselineRate <= 0 || adaptiveRate <= 0) continue;
      final minutesGained =
          currentBatteryPercent *
          (1 / adaptiveRate - 1 / baselineRate) *
          Duration.minutesPerHour;
      return BatteryRuntimeComparison(
        baselineDischargePercentPerHour: baselineRate,
        adaptiveDischargePercentPerHour: adaptiveRate,
        estimatedMinutesGained: minutesGained,
      );
    }
  }
  return null;
}

class Policy {
  const Policy(this.name, this.next, this.reason);
  final String name, next, reason;
}

List<Policy> policyFor(
  Scenario s, {
  int batteryThreshold = 25,
  bool quietHoursActive = false,
}) {
  final focusActivity = const {
    'focus',
    'night focus',
  }.contains(s.activity.toLowerCase());
  return [
    Policy(
      'Normal notifications',
      quietHoursActive ||
              s.battery <= batteryThreshold ||
              s.environment == 'Noisy' ||
              focusActivity
          ? 'Reduced'
          : 'Normal',
      'Limit interruptions and wake-ups.',
    ),
    Policy(
      'Low priority alerts',
      quietHoursActive || s.battery <= batteryThreshold || focusActivity
          ? 'Batched'
          : 'Grouped',
      'Collect low-urgency alerts into fewer delivery windows.',
    ),
    Policy(
      'Motion sampling',
      s.battery <= batteryThreshold ? '1 Hz requested' : '5 Hz requested',
      'Keep enough motion detail to classify activity.',
    ),
    Policy(
      'GPS',
      s.battery <= batteryThreshold
          ? 'Reduced sampling'
          : s.activity == 'Navigation'
          ? 'High sampling'
          : 'Balanced sampling',
      'Keep location guidance available when needed.',
    ),
    Policy(
      'Background sync',
      s.battery <= batteryThreshold || s.network == 'Poor network'
          ? 'Delayed'
          : 'Normal',
      'Defer non-critical traffic until conditions improve.',
    ),
    Policy(
      'Large downloads',
      s.battery <= batteryThreshold || s.network == 'Poor network'
          ? 'Disabled'
          : 'Wi-Fi only',
      'Avoid expensive or unreliable transfers.',
    ),
    Policy(
      'Background tasks',
      s.battery <= batteryThreshold ||
              s.environment == 'High temperature' ||
              focusActivity
          ? 'Restricted'
          : 'Balanced',
      'Reserve processing time for the active context.',
    ),
    Policy(
      'Brightness',
      s.battery <= batteryThreshold ? 'Optimized' : 'Adaptive',
      'Balance screen visibility with battery reserve.',
    ),
  ];
}
