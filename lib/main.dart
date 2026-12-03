import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:geolocator/geolocator.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

export 'models/context_models.dart';

import 'models/context_models.dart';
import 'screens/adaptive_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/classification_screen.dart';
import 'screens/overview_screen.dart';
import 'screens/policy_screen.dart';
import 'screens/resources_screen.dart';
import 'screens/scenario_lab_screen.dart';
import 'screens/sensor_monitor_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/timeline_screen.dart';
import 'services/vad_implementation.dart';
import 'widgets/brand_widgets.dart';
import 'widgets/walkthrough_dialog.dart';

void main() => runApp(const ContextOs());

class ContextOs extends StatelessWidget {
  const ContextOs({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Adaptix',
    theme: ThemeData(
      useMaterial3: true,
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: AdaptixPalette.accent,
            surface: AdaptixPalette.panel,
          ).copyWith(
            primary: AdaptixPalette.accent,
            onPrimary: AdaptixPalette.panel,
            secondary: AdaptixPalette.ink,
            onSurface: AdaptixPalette.ink,
            outline: AdaptixPalette.rule,
          ),
      scaffoldBackgroundColor: AdaptixPalette.paper,
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontFamily: 'serif',
          fontSize: 38,
          height: 1.04,
          letterSpacing: -1.1,
          fontWeight: FontWeight.w700,
          color: AdaptixPalette.ink,
        ),
        titleMedium: TextStyle(
          color: AdaptixPalette.ink,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(color: AdaptixPalette.mutedInk, height: 1.45),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AdaptixPalette.ink,
          foregroundColor: AdaptixPalette.panel,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(3)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AdaptixPalette.ink,
          side: const BorderSide(color: AdaptixPalette.ink),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(3)),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AdaptixPalette.rule,
        thickness: 0.8,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        backgroundColor: AdaptixPalette.panel,
        indicatorColor: AdaptixPalette.accentWash,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
            color: states.contains(WidgetState.selected)
                ? AdaptixPalette.accent
                : AdaptixPalette.mutedInk,
          ),
        ),
      ),
    ),
    home: const ContextOsApp(),
  );
}

class ContextOsApp extends StatefulWidget {
  const ContextOsApp({super.key});
  @override
  State<ContextOsApp> createState() => _ContextOsAppState();
}

class _ContextOsAppState extends State<ContextOsApp>
    with WidgetsBindingObserver {
  Screen screen = Screen.overview;
  String currentId = 'walking';
  String selectedId = 'walking';
  String feedback = '';
  static const MethodChannel _sensorChannel = MethodChannel(
    'contextos/sensors',
  );
  static const MethodChannel _healthChannel = MethodChannel('contextos/health');
  static const MethodChannel _priorityChannel = MethodChannel(
    'contextos/priority',
  );
  static const MethodChannel _emergencyCallChannel = MethodChannel(
    'contextos/emergency_call',
  );
  static const Duration _normalMotionSamplingPeriod = Duration(
    milliseconds: 200,
  );
  final Battery _battery = Battery();
  final Connectivity _connectivity = Connectivity();
  final Health _health = Health();
  final AudioRecorder _noiseRecorder = AudioRecorder();
  final VadPlus _vadHandler = VadPlus();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  StreamSubscription<AccelerometerEvent>? _accelerometerSubscription;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<Amplitude>? _noiseSubscription;
  StreamSubscription<VadEvent>? _vadEventSubscription;
  Timer? _batteryTimer;
  Timer? _adaptationTimer;
  int liveBattery = 100;
  String liveNetwork = 'Checking';
  double motionMagnitude = 0;
  double speedMps = 0;
  double ambientLightLux = 0;
  double noiseDb = 30;
  double? _lastRawNoiseDbfs;
  double? _smoothedNoiseDb;
  int adaptiveVolume = 50;
  double adaptiveBrightness = 0.5;
  int _motionSamplesThisSession = 0;
  Duration _motionSamplingPeriod = _normalMotionSamplingPeriod;
  Duration _lastMotionSessionDuration = Duration.zero;
  DateTime? _motionSessionStartedAt;
  bool liveMode = false;
  bool sensorsGranted = false;
  bool locationGranted = false;
  bool locationServiceEnabled = false;
  bool microphoneGranted = false;
  bool speechDetected = false;
  bool voiceDetectionAvailable = false;
  bool _vadInitialized = false;
  bool healthLoading = false;
  bool notificationAccessEnabled = false;
  bool lightSensorAvailable = false;
  bool _flashlightActive = false;
  bool motionSensorAvailable = false;
  double? heartRateBpm;
  int? healthSteps;
  double? activeCalories;
  double? bloodOxygenPercent;
  int? sleepSessionMinutes;
  String healthStatus = 'Watch data has not been loaded';
  List<PriorityContact> priorityContacts = [];
  List<PriorityApp> priorityApps = [];
  String permissionSummary = 'Permissions have not been requested';
  final UserSettings userSettings = UserSettings();
  final ActivityClassifier _activityClassifier = ActivityClassifier();
  final List<String> events = [];
  final List<AnalyticsSample> analyticsSamples = [];
  final List<BatteryEvaluationSession> batteryEvaluationSessions = [];
  final List<Scenario> customScenarios = [];
  final Map<String, String> corrections = {};
  Timer? _scheduleTimer;
  DateTime? _lastAnalyticsSample;
  bool _loudEnvironment = false;
  bool _noiseVolumeBoostActive = false;
  bool _lowBatteryBrightnessApplied = false;
  bool _scheduledModeActive = false;
  bool _emergencyCallInProgress = false;
  bool _androidBackgroundSessionEnabled = false;
  bool _homeWidgetInitialized = false;
  DateTime? _lastHomeWidgetSync;
  BatteryEvaluationSession? activeBatteryEvaluation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vadEventSubscription = _vadHandler.events.listen((event) {
      if (event is VadRealSpeechStart && mounted) {
        setState(() => speechDetected = true);
      } else if ((event is VadSpeechEnd || event is VadMisfire) && mounted) {
        setState(() => speechDetected = false);
      } else if (event is VadFrameProcessed) {
        _handleVadFrame(event.audioData);
      } else if (event is VadError && mounted) {
        setState(() => feedback = 'Voice detector: ${event.message}');
      }
    });
    unawaited(_loadStoredData());
    unawaited(_syncHomeWidget(force: true));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showWalkthroughIfNeeded());
    });
    unawaited(_refreshNotificationAccess());
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((
      results,
    ) {
      if (!mounted) return;
      setState(() {
        liveNetwork = results.isEmpty
            ? 'Offline'
            : results.first.name
                  .replaceAllMapped(
                    RegExp(r'([A-Z])'),
                    (match) => ' ${match.group(0)}',
                  )
                  .trim();
      });
      _applyLiveContext();
      unawaited(_syncHomeWidget());
    });
    _scheduleTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _checkScheduledMode(),
    );
  }

  Future<void> _showWalkthroughIfNeeded({bool force = false}) async {
    final preferences = await SharedPreferences.getInstance();
    if (!force && preferences.getBool('adaptix.walkthroughComplete') == true) {
      return;
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AdaptixWalkthrough(
        onFinish: () {
          setState(() => screen = Screen.overview);
          Navigator.of(dialogContext).pop();
        },
        onScreenChanged: (value) => setState(() => screen = value),
      ),
    );
    await preferences.setBool('adaptix.walkthroughComplete', true);
  }

  Future<void> _showSectionHelp() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(screenTitle(screen)),
      content: Text(_sectionHelpText(screen)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Got it'),
        ),
      ],
    ),
  );

  Future<void> _syncHomeWidget({bool force = false}) async {
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    final now = DateTime.now();
    if (!force &&
        _lastHomeWidgetSync != null &&
        now.difference(_lastHomeWidgetSync!) < const Duration(minutes: 1)) {
      return;
    }
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          !_homeWidgetInitialized) {
        await HomeWidget.setAppGroupId('group.com.example.contextosFlutter');
        _homeWidgetInitialized = true;
      }
      await HomeWidget.saveWidgetData<bool>('liveMode', liveMode);
      await HomeWidget.saveWidgetData<String>('context', currentId);
      await HomeWidget.saveWidgetData<int>('battery', liveBattery);
      await HomeWidget.saveWidgetData<String>('network', liveNetwork);
      await HomeWidget.saveWidgetData<String>(
        'noise',
        liveMode && microphoneGranted
            ? '${noiseDb.toStringAsFixed(0)} dB estimated'
            : 'Unavailable',
      );
      await HomeWidget.saveWidgetData<int>(
        'sampleCount',
        analyticsSamples.length,
      );
      await HomeWidget.saveWidgetData<String>(
        'updatedAt',
        now.toLocal().toString(),
      );
      await HomeWidget.updateWidget(
        androidName: 'com.example.contextos_flutter.AdaptixHomeWidgetProvider',
        iOSName: 'AdaptixHomeWidget',
      );
      _lastHomeWidgetSync = now;
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => feedback =
              'Home-screen widget could not be updated: ${error.message ?? error.code}',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => feedback = 'Home-screen widgets are unavailable in this build.',
        );
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    _accelerometerSubscription?.cancel();
    _positionSubscription?.cancel();
    _noiseSubscription?.cancel();
    _vadEventSubscription?.cancel();
    _batteryTimer?.cancel();
    _adaptationTimer?.cancel();
    _scheduleTimer?.cancel();
    unawaited(_noiseRecorder.dispose());
    _vadHandler.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        liveMode &&
        (defaultTargetPlatform != TargetPlatform.android ||
            !_androidBackgroundSessionEnabled)) {
      unawaited(_stopLiveAnalysis());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_refreshNotificationAccess());
    }
  }

  Future<void> _loadStoredData() async {
    final preferences = await SharedPreferences.getInstance();
    final savedEvents = preferences.getStringList('contextos.events') ?? [];
    final rawSamples = preferences.getString('contextos.analytics');
    final rawBatteryEvaluations = preferences.getString(
      'contextos.batteryEvaluations',
    );
    final rawScenarios = preferences.getString('contextos.scenarios');
    final rawSettings = preferences.getString('contextos.settings');
    final rawCorrections = preferences.getString('contextos.corrections');
    try {
      if (rawSettings != null) {
        userSettings.updateFromJson(
          jsonDecode(rawSettings) as Map<String, dynamic>,
        );
      }
      if (rawScenarios != null) {
        customScenarios.addAll(
          (jsonDecode(rawScenarios) as List<dynamic>).map(
            (item) => Scenario.fromJson(item as Map<String, dynamic>),
          ),
        );
      }
      if (rawSamples != null) {
        analyticsSamples.addAll(
          (jsonDecode(rawSamples) as List<dynamic>).map(
            (item) => AnalyticsSample.fromJson(item as Map<String, dynamic>),
          ),
        );
      }
      if (rawBatteryEvaluations != null) {
        batteryEvaluationSessions.addAll(
          (jsonDecode(rawBatteryEvaluations) as List<dynamic>).map(
            (item) =>
                BatteryEvaluationSession.fromJson(item as Map<String, dynamic>),
          ),
        );
      }
      if (rawCorrections != null) {
        corrections.addAll(
          Map<String, String>.from(
            jsonDecode(rawCorrections) as Map<String, dynamic>,
          ),
        );
      }
      if (mounted) {
        setState(() {
          if (userSettings.saveHistory) events.addAll(savedEvents);
        });
      }
      _checkScheduledMode();
      unawaited(_syncPrioritySelections());
    } on FormatException {
      if (mounted) {
        setState(() => feedback = 'Some saved data could not be loaded.');
      }
    } on TypeError {
      if (mounted) {
        setState(() => feedback = 'Some saved data could not be loaded.');
      }
    }
  }

  Future<void> _persistSettings() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'contextos.settings',
      jsonEncode(userSettings.toJson()),
    );
  }

  void _recordEvent(String message) {
    final timestamp = DateTime.now().toIso8601String();
    setState(() => events.insert(0, '$timestamp | $message'));
    if (userSettings.saveHistory) unawaited(_persistEvents());
  }

  Future<void> _persistEvents() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(
      'contextos.events',
      events.take(300).toList(),
    );
  }

  Future<void> _persistScenarios() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'contextos.scenarios',
      jsonEncode(customScenarios.map((scenario) => scenario.toJson()).toList()),
    );
  }

  Future<void> _persistCorrections() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'contextos.corrections',
      jsonEncode(corrections),
    );
  }

  Future<void> _persistAnalytics() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'contextos.analytics',
      jsonEncode(analyticsSamples.map((sample) => sample.toJson()).toList()),
    );
  }

  Future<void> _persistBatteryEvaluations() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      'contextos.batteryEvaluations',
      jsonEncode(
        batteryEvaluationSessions.map((session) => session.toJson()).toList(),
      ),
    );
  }

  void _recordAnalyticsSample() {
    if (!userSettings.recordAnalytics || !liveMode) return;
    final now = DateTime.now();
    if (_lastAnalyticsSample != null &&
        now.difference(_lastAnalyticsSample!) < const Duration(seconds: 15)) {
      return;
    }
    _lastAnalyticsSample = now;
    analyticsSamples.insert(
      0,
      AnalyticsSample(
        timestamp: now,
        context: currentId,
        battery: liveBattery,
        network: liveNetwork,
        motion: motionSensorAvailable ? motionMagnitude : null,
        noise: microphoneGranted ? noiseDb : null,
        light: lightSensorAvailable ? ambientLightLux : null,
      ),
    );
    if (analyticsSamples.length > 500) {
      analyticsSamples.removeRange(500, analyticsSamples.length);
    }
    unawaited(_persistAnalytics());
  }

  String _contextSignature() {
    final offline =
        liveNetwork.toLowerCase().contains('offline') ||
        liveNetwork.toLowerCase().contains('none');
    final motion = !motionSensorAvailable
        ? 'unavailable'
        : speedMps > 4.5
        ? 'fast'
        : speedMps >= 1.8 || motionMagnitude >= 24
        ? 'running'
        : motionMagnitude < 18
        ? 'still'
        : 'moving';
    return '${liveBattery <= userSettings.batteryThreshold ? 'low' : 'ok'}|'
        '${offline ? 'offline' : 'online'}|'
        '${noiseDb >= userSettings.noiseThreshold ? 'noisy' : 'quiet'}|'
        '${userSettings.focusModeEnabled ? 'focus' : 'normal'}|$motion';
  }

  void _correctContext(String correctedId) {
    final corrected = scenarioById(correctedId, customScenarios);
    corrections[_contextSignature()] = correctedId;
    setState(() {
      currentId = correctedId;
      selectedId = correctedId;
      feedback =
          'Thanks — this correction will be remembered for similar signals.';
    });
    unawaited(_persistCorrections());
    _recordEvent('Context corrected to ${corrected.activity}');
  }

  void _addCustomScenario(Scenario scenario) {
    setState(() {
      customScenarios.add(scenario);
      selectedId = scenario.id;
    });
    unawaited(_persistScenarios());
    _recordEvent('Custom scenario created: ${scenario.name}');
  }

  bool _isQuietHours(DateTime now) {
    final minute = now.hour * 60 + now.minute;
    final start = userSettings.quietHoursStart;
    final end = userSettings.quietHoursEnd;
    return start == end ||
        (start < end
            ? minute >= start && minute < end
            : minute >= start || minute < end);
  }

  void _checkScheduledMode() {
    final active =
        userSettings.quietHoursEnabled && _isQuietHours(DateTime.now());
    if (active == _scheduledModeActive) return;
    _scheduledModeActive = active;
    userSettings.quietHoursActive = active;
    if (mounted) {
      setState(
        () => feedback = active
            ? 'Quiet hours are active.'
            : 'Quiet hours ended.',
      );
      _recordEvent(
        active ? 'Scheduled quiet mode enabled' : 'Scheduled quiet mode ended',
      );
    }
  }

  void _updateSettings() {
    setState(() {});
    _updateMotionSampling();
    if (liveMode) _applyLiveContext();
    unawaited(_persistSettings());
    unawaited(_syncPrioritySelections());
    _checkScheduledMode();
  }

  void _startAccelerometerStream(Duration samplingPeriod) {
    _motionSamplingPeriod = samplingPeriod;
    _accelerometerSubscription =
        accelerometerEventStream(samplingPeriod: samplingPeriod)
            .listen((event) {
              if (!mounted) return;
              final magnitude = event.x.abs() + event.y.abs() + event.z.abs();
              setState(() {
                motionMagnitude = magnitude;
                _motionSamplesThisSession++;
              });
              _applyLiveContext();
            });
  }

  void _updateMotionSampling() {
    if (!liveMode || !motionSensorAvailable) return;
    final samplingPeriod = activeBatteryEvaluation?.mode == 'baseline'
        ? _normalMotionSamplingPeriod
        : motionSamplingPeriodForBattery(
            batteryLevel: liveBattery,
            batteryThreshold: userSettings.batteryThreshold,
          );
    if (samplingPeriod == _motionSamplingPeriod) return;
    unawaited(_accelerometerSubscription?.cancel());
    _startAccelerometerStream(samplingPeriod);
    _recordEvent(
      samplingPeriod > _normalMotionSamplingPeriod
          ? 'Motion sampling reduced to conserve battery'
          : 'Normal motion sampling restored',
    );
  }

  Future<void> _startBatteryEvaluation(String mode) async {
    if (!liveMode) {
      setState(
        () => feedback = 'Start live analysis before evaluating a policy.',
      );
      return;
    }
    if (activeBatteryEvaluation != null) {
      setState(() => feedback = 'Stop the current evaluation first.');
      return;
    }
    if (mode != 'baseline' && mode != 'adaptive') {
      setState(() => feedback = 'Unknown battery evaluation mode.');
      return;
    }
    if (mode == 'baseline' && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _sensorChannel.invokeMethod<int>('restoreVolumes');
        _noiseVolumeBoostActive = false;
        await _sensorChannel.invokeMethod<bool>('resetSystemAdaptation');
        _lowBatteryBrightnessApplied = false;
        if (_flashlightActive) await _setFlashlight(false);
      } on PlatformException catch (error) {
        setState(
          () => feedback =
              error.message ?? 'Could not prepare baseline measurements.',
        );
        return;
      } on MissingPluginException {
        setState(
          () => feedback = 'Device controls are unavailable for baseline mode.',
        );
        return;
      }
    }
    setState(() {
      activeBatteryEvaluation = BatteryEvaluationSession(
        mode: mode,
        startedAt: DateTime.now(),
        startBatteryPercent: liveBattery,
        platform: defaultTargetPlatform.name,
      );
      if (mode == 'baseline') {
        _loudEnvironment = false;
        adaptiveVolume = 50;
      }
      feedback =
          '${mode == 'baseline' ? 'Baseline' : 'Adaptive'} evaluation started.';
    });
    _updateMotionSampling();
    _recordEvent(
      '${mode == 'baseline' ? 'Baseline' : 'Adaptive'} battery evaluation started',
    );
  }

  Future<void> _finishBatteryEvaluation({bool updateSampling = true}) async {
    final session = activeBatteryEvaluation;
    if (session == null) return;
    final finished = session.finish(
      endedAt: DateTime.now(),
      endBatteryPercent: liveBattery,
    );
    setState(() {
      activeBatteryEvaluation = null;
      batteryEvaluationSessions.add(finished);
      if (batteryEvaluationSessions.length > 100) {
        batteryEvaluationSessions.removeRange(
          0,
          batteryEvaluationSessions.length - 100,
        );
      }
      feedback = finished.isUsable
          ? 'Evaluation saved and available for comparison.'
          : 'Evaluation saved; at least 30 minutes and 1% battery discharge are needed for a runtime estimate.';
    });
    await _persistBatteryEvaluations();
    _recordEvent('${session.mode} battery evaluation finished');
    if (updateSampling) _updateMotionSampling();
  }

  Future<void> _stopBatteryEvaluation() => _finishBatteryEvaluation();

  Future<void> _setAutomaticFlashlight(bool enabled) async {
    if (enabled) {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        if (mounted) {
          setState(
            () => feedback =
                'Allow camera access to enable the automatic flashlight.',
          );
        }
        return;
      }
      try {
        final available = await _sensorChannel.invokeMethod<bool>(
          'hasFlashlight',
        );
        if (available != true) {
          if (mounted) {
            setState(
              () => feedback = 'Automatic flashlight requires a camera flash on this device.',
            );
          }
          return;
        }
        final snapshot = await _sensorChannel
            .invokeMethod<Map<Object?, Object?>>('getSensorSnapshot');
        if (snapshot?['hasLightSensor'] != true) {
          if (mounted) {
            setState(
              () => feedback =
                  'Automatic flashlight requires an ambient-light sensor.',
            );
          }
          return;
        }
      } on PlatformException catch (error) {
        if (mounted) {
          setState(
            () => feedback =
                error.message ??
                'Flashlight availability could not be checked.',
          );
        }
        return;
      } on MissingPluginException {
        if (mounted) {
          setState(
            () =>
                feedback = 'Flashlight controls are unavailable in this build.',
          );
        }
        return;
      }
    }
    userSettings.automaticFlashlightEnabled = enabled;
    _updateSettings();
    if (!enabled && _flashlightActive) {
      try {
        await _setFlashlight(false);
      } on PlatformException catch (error) {
        if (mounted) {
          setState(
            () => feedback =
                error.message ?? 'The flashlight could not be turned off.',
          );
        }
      } on MissingPluginException {
        if (mounted) {
          setState(
            () =>
                feedback = 'Flashlight controls are unavailable in this build.',
          );
        }
      }
    }
  }

  Future<void> _setFlashlight(bool enabled) async {
    await _sensorChannel.invokeMethod<void>('setFlashlight', {
      'enabled': enabled,
    });
    _flashlightActive = enabled;
  }

  Future<bool> _playHapticCue({bool test = false}) async {
    try {
      if (!await Vibration.hasVibrator()) {
        if (mounted) {
          setState(() => feedback = 'This device reports no vibration motor.');
        }
        return false;
      }
      await Vibration.vibrate(duration: 100, amplitude: 180, sharpness: 0.7);
      if (test && mounted) {
        setState(
          () => feedback = 'Haptic test sent. Check device haptics and silent-mode settings if you felt nothing.',
        );
      }
      return true;
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => feedback = 'Haptic feedback failed: ${error.message}');
      }
      return false;
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => feedback = 'Haptic feedback is unavailable on this device.',
        );
      }
      return false;
    }
  }

  Future<void> _readHealthData() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _readAndroidHealthData();
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.iOS) {
      setState(
        () =>
            healthStatus = 'Watch-health data is unavailable on this platform.',
      );
      return;
    }
    setState(() {
      healthLoading = true;
      healthStatus = 'Requesting read-only access to Apple Health…';
    });
    try {
      final values = await _healthChannel.invokeMapMethod<String, Object?>(
        'readSnapshot',
      );
      if (!mounted) return;
      setState(() {
        heartRateBpm = (values?['heartRate'] as num?)?.toDouble();
        healthSteps = (values?['steps'] as num?)?.round();
        activeCalories = (values?['activeCalories'] as num?)?.toDouble();
        bloodOxygenPercent = null;
        sleepSessionMinutes = null;
        healthStatus =
            heartRateBpm == null &&
                healthSteps == null &&
                activeCalories == null
            ? 'No recent permitted samples. Check Apple Health permissions and watch sync.'
            : 'Read from Apple Health on request; not stored by Adaptix.';
        healthLoading = false;
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          healthStatus = error.message ?? 'Apple Health could not be read.';
          healthLoading = false;
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          healthStatus =
              'Apple Health integration is unavailable in this build.';
          healthLoading = false;
        });
      }
    }
  }

  Future<void> _readAndroidHealthData() async {
    setState(() {
      healthLoading = true;
      healthStatus = 'Checking Health Connect…';
    });
    try {
      await _health.configure();
      final status = await _health.getHealthConnectSdkStatus();
      if (status ==
          HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
        await _health.installHealthConnect();
        if (mounted) {
          setState(() {
            healthStatus =
                'Install or update Health Connect, then refresh watch data.';
            healthLoading = false;
          });
        }
        return;
      }
      if (status != HealthConnectSdkStatus.sdkAvailable) {
        if (mounted) {
          setState(() {
            healthStatus = 'Health Connect needs Android 9 (API 28) or later and a supported device.';
            healthLoading = false;
          });
        }
        return;
      }

      const types = [
        HealthDataType.HEART_RATE,
        HealthDataType.STEPS,
        HealthDataType.ACTIVE_ENERGY_BURNED,
        HealthDataType.BLOOD_OXYGEN,
        HealthDataType.SLEEP_SESSION,
      ];
      final missingTypes = <HealthDataType>[];
      final missingPermissions = <HealthDataAccess>[];
      for (final type in types) {
        final hasPermission =
            await _health.hasPermissions(
              [type],
              permissions: [HealthDataAccess.READ],
            ) ??
            false;
        if (!hasPermission) {
          missingTypes.add(type);
          missingPermissions.add(HealthDataAccess.READ);
        }
      }
      if (missingTypes.isNotEmpty) {
        final requested = await _health.requestAuthorization(
          missingTypes,
          permissions: missingPermissions,
        );
        if (!requested) {
          if (mounted) {
            setState(() {
              healthStatus = 'Health Connect read access was not granted.';
              healthLoading = false;
            });
          }
          return;
        }
      }

      final now = DateTime.now();
      final dayStart = DateTime(now.year, now.month, now.day);
      final hasHeartRate =
          await _health.hasPermissions(
            [HealthDataType.HEART_RATE],
            permissions: [HealthDataAccess.READ],
          ) ??
          false;
      final hasSteps =
          await _health.hasPermissions(
            [HealthDataType.STEPS],
            permissions: [HealthDataAccess.READ],
          ) ??
          false;
      final hasActiveEnergy =
          await _health.hasPermissions(
            [HealthDataType.ACTIVE_ENERGY_BURNED],
            permissions: [HealthDataAccess.READ],
          ) ??
          false;
      final hasBloodOxygen =
          await _health.hasPermissions(
            [HealthDataType.BLOOD_OXYGEN],
            permissions: [HealthDataAccess.READ],
          ) ??
          false;
      final hasSleep =
          await _health.hasPermissions(
            [HealthDataType.SLEEP_SESSION],
            permissions: [HealthDataAccess.READ],
          ) ??
          false;
      final heartData = hasHeartRate
          ? await _health.getHealthDataFromTypes(
              types: [HealthDataType.HEART_RATE],
              startTime: now.subtract(const Duration(days: 7)),
              endTime: now,
              limit: 1,
            )
          : <HealthDataPoint>[];
      final energyData = hasActiveEnergy
          ? await _health.getHealthDataFromTypes(
              types: [HealthDataType.ACTIVE_ENERGY_BURNED],
              startTime: dayStart,
              endTime: now,
            )
          : <HealthDataPoint>[];
      final oxygenData = hasBloodOxygen
          ? await _health.getHealthDataFromTypes(
              types: [HealthDataType.BLOOD_OXYGEN],
              startTime: now.subtract(const Duration(days: 7)),
              endTime: now,
              limit: 1,
            )
          : <HealthDataPoint>[];
      final sleepData = hasSleep
          ? await _health.getHealthDataFromTypes(
              types: [HealthDataType.SLEEP_SESSION],
              startTime: now.subtract(const Duration(days: 7)),
              endTime: now,
            )
          : <HealthDataPoint>[];
      final stepSamples = hasSteps
          ? await _health.getHealthDataFromTypes(
              types: [HealthDataType.STEPS],
              startTime: dayStart,
              endTime: now,
              limit: 1,
            )
          : <HealthDataPoint>[];
      final steps = hasSteps && stepSamples.isNotEmpty
          ? await _health.getTotalStepsInInterval(dayStart, now)
          : null;
      final heartRate =
          heartData.isEmpty || heartData.first.value is! NumericHealthValue
          ? null
          : (heartData.first.value as NumericHealthValue).numericValue
                .toDouble();
      final activeEnergy = energyData.isEmpty
          ? null
          : energyData
                .where((point) => point.value is NumericHealthValue)
                .fold<double>(
                  0,
                  (total, point) =>
                      total + (point.value as NumericHealthValue).numericValue,
                );
      final bloodOxygen =
          oxygenData.isEmpty || oxygenData.first.value is! NumericHealthValue
          ? null
          : (oxygenData.first.value as NumericHealthValue).numericValue
                .toDouble();
      final latestSleep = sleepData.isEmpty
          ? null
          : sleepData.reduce(
              (latest, point) =>
                  point.dateTo.isAfter(latest.dateTo) ? point : latest,
            );
      final sleepMinutes = latestSleep?.dateTo
          .difference(latestSleep.dateFrom)
          .inMinutes;
      if (!mounted) return;
      setState(() {
        heartRateBpm = heartRate;
        healthSteps = steps;
        activeCalories = activeEnergy;
        bloodOxygenPercent = bloodOxygen;
        sleepSessionMinutes = sleepMinutes;
        healthStatus =
            heartRate == null &&
                steps == null &&
                activeEnergy == null &&
                bloodOxygen == null &&
                sleepMinutes == null
            ? 'No synced watch samples found. Sync the watch in its companion app, then refresh.'
            : 'Read from Health Connect on request; not stored by Adaptix.';
        healthLoading = false;
      });
    } on HealthException catch (error) {
      if (mounted) {
        setState(() {
          healthStatus = 'Health Connect could not be read: ${error.cause}';
          healthLoading = false;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          healthStatus = error.message ?? 'Health Connect could not be read.';
          healthLoading = false;
        });
      }
    } on MissingPluginException {
      if (mounted) {
        setState(() {
          healthStatus = 'Health Connect is unavailable in this build.';
          healthLoading = false;
        });
      }
    }
  }

  Future<List<PriorityContact>> _loadPriorityContacts() async {
    if (defaultTargetPlatform != TargetPlatform.android) return [];
    final permission = await Permission.contacts.request();
    if (!permission.isGranted) {
      setState(
        () => feedback = 'Allow contacts access to choose priority people.',
      );
      return [];
    }
    try {
      final values = await _priorityChannel.invokeListMethod<Object?>(
        'listContacts',
      );
      final contacts =
          values
              ?.whereType<Map<Object?, Object?>>()
              .map(
                (value) => PriorityContact(
                  id: value['id'] as String,
                  name: value['name'] as String,
                ),
              )
              .toList() ??
          [];
      if (mounted) setState(() => priorityContacts = contacts);
      return contacts;
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () =>
              feedback = error.message ?? 'Device contacts could not be read.',
        );
      }
      return [];
    }
  }

  Future<List<EmergencyContact>> _loadEmergencyContacts() async {
    if (defaultTargetPlatform != TargetPlatform.android) return [];
    final permission = await Permission.contacts.request();
    if (!permission.isGranted) {
      if (mounted) {
        setState(
          () => feedback =
              'Allow contacts access to choose an emergency contact.',
        );
      }
      return [];
    }
    try {
      final values = await _priorityChannel.invokeListMethod<Object?>(
        'listEmergencyContacts',
      );
      final contacts =
          values
              ?.whereType<Map<Object?, Object?>>()
              .map(
                (value) => EmergencyContact(
                  id: value['id'] as String,
                  name: value['name'] as String,
                  phoneNumber: value['phoneNumber'] as String,
                ),
              )
              .toList() ??
          [];
      if (mounted) setState(() {});
      return contacts;
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => feedback =
              error.message ?? 'Emergency contacts could not be read.',
        );
      }
      return [];
    }
  }

  void _handleLowHeartRate(int heartRateBpm) {
    if (_emergencyCallInProgress) return;
    final phoneNumber = userSettings.emergencyPhoneNumber;
    if (phoneNumber == null || phoneNumber.isEmpty) {
      setState(
        () => feedback =
            'Heart rate reached $heartRateBpm bpm. Choose an emergency contact in Settings.',
      );
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      setState(
        () => feedback =
            'Heart rate reached $heartRateBpm bpm. Automatic calling is only supported on Android.',
      );
      return;
    }
    unawaited(_callEmergencyContact(heartRateBpm, phoneNumber));
  }

  Future<void> _callEmergencyContact(
    int heartRateBpm,
    String phoneNumber,
  ) async {
    _emergencyCallInProgress = true;
    try {
      final permission = await Permission.phone.request();
      if (!permission.isGranted) {
        if (mounted) {
          setState(
            () => feedback =
                'Heart rate reached $heartRateBpm bpm, but call permission was not granted.',
          );
        }
        return;
      }
      await _emergencyCallChannel.invokeMethod<void>('placeCall', {
        'phoneNumber': phoneNumber,
      });
      if (mounted) {
        setState(
          () => feedback =
              'Calling ${userSettings.emergencyContactName ?? 'emergency contact'} · heart rate $heartRateBpm bpm.',
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => feedback =
              'Could not place emergency call: ${error.message ?? error.code}',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => feedback = 'Automatic calling is unavailable in this build.',
        );
      }
    } finally {
      _emergencyCallInProgress = false;
    }
  }

  Future<List<PriorityApp>> _loadPriorityApps() async {
    if (defaultTargetPlatform != TargetPlatform.android) return [];
    try {
      final values = await _priorityChannel.invokeListMethod<Object?>(
        'listApps',
      );
      final apps =
          values
              ?.whereType<Map<Object?, Object?>>()
              .map(
                (value) => PriorityApp(
                  packageName: value['packageName'] as String,
                  label: value['label'] as String,
                ),
              )
              .toList() ??
          [];
      if (mounted) setState(() => priorityApps = apps);
      return apps;
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () =>
              feedback = error.message ?? 'Installed apps could not be listed.',
        );
      }
      return [];
    }
  }

  Future<void> _refreshNotificationAccess() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final enabled = await _priorityChannel.invokeMethod<bool>(
        'notificationAccessEnabled',
      );
      if (mounted && enabled != null) {
        setState(() => notificationAccessEnabled = enabled);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => feedback =
              error.message ?? 'Notification access status is unavailable.',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => feedback = 'Android alert priority controls are unavailable.',
        );
      }
    }
  }

  Future<void> _openNotificationAccessSettings() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _priorityChannel.invokeMethod<bool>(
        'openNotificationAccessSettings',
      );
    } on PlatformException catch (error) {
      setState(() {
        feedback =
            error.message ?? 'Notification access settings could not open.';
      });
    } on MissingPluginException {
      setState(
        () => feedback = 'Notification access settings are unavailable.',
      );
    }
  }

  Future<void> _syncPrioritySelections() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _priorityChannel.invokeMethod<bool>('syncPrioritySelections', {
        'contactIds': userSettings.priorityContactIds,
        'appPackages': userSettings.priorityAppPackages,
        'targetVolume': userSettings.priorityVolumeTarget,
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => feedback =
              error.message ?? 'Priority selections could not be saved.',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => feedback = 'Android alert priority controls are unavailable.',
        );
      }
    }
  }

  void _calibrateNoise(double referenceDb) {
    final rawDbfs = _lastRawNoiseDbfs;
    if (rawDbfs == null) {
      setState(
        () => feedback =
            'Start live analysis and wait for a microphone reading first.',
      );
      return;
    }
    userSettings.noiseCalibrationOffset = referenceDb - rawDbfs;
    _smoothedNoiseDb = referenceDb;
    setState(() {
      noiseDb = referenceDb;
      feedback = 'Microphone level adjusted to the reference meter. Readings remain approximate.';
    });
    unawaited(_persistSettings());
    _recordEvent('Microphone level calibrated against a reference meter');
  }

  Future<void> _testHaptics() => _playHapticCue(test: true);

  Future<void> _exportAnalytics() async {
    if (analyticsSamples.isEmpty) {
      setState(
        () =>
            feedback = 'Start live analysis to collect data before exporting.',
      );
      return;
    }
    final rows = <String>[
      'timestamp,context,battery_percent,network,motion_magnitude,estimated_noise_db,ambient_light_lux',
      ...analyticsSamples.reversed.map(
        (sample) => [
          sample.timestamp.toIso8601String(),
          sample.context,
          sample.battery,
          '"${sample.network.replaceAll('"', '""')}"',
          sample.motion?.toStringAsFixed(2) ?? '',
          sample.noise?.toStringAsFixed(1) ?? '',
          sample.light?.toStringAsFixed(1) ?? '',
        ].join(','),
      ),
    ];
    await SharePlus.instance.share(
      ShareParams(text: rows.join('\n'), subject: 'Adaptix sensor analytics'),
    );
  }

  Future<void> _clearLocalData() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove('contextos.events');
    await preferences.remove('contextos.analytics');
    await preferences.remove('contextos.batteryEvaluations');
    await preferences.remove('contextos.scenarios');
    await preferences.remove('contextos.corrections');
    userSettings.priorityContactIds.clear();
    userSettings.priorityAppPackages.clear();
    userSettings.emergencyContactId = null;
    userSettings.emergencyContactName = null;
    userSettings.emergencyPhoneNumber = null;
    await _persistSettings();
    await _syncPrioritySelections();
    setState(() {
      events.clear();
      analyticsSamples.clear();
      batteryEvaluationSessions.clear();
      activeBatteryEvaluation = null;
      customScenarios.clear();
      corrections.clear();
      currentId = 'walking';
      selectedId = 'walking';
      feedback = 'Local history and saved scenarios were deleted.';
    });
  }

  void _handleVadFrame(Float32List samples) {
    if (samples.isEmpty) return;
    var power = 0.0;
    for (final sample in samples) {
      final value = sample;
      power += value * value;
    }
    final rms = math.sqrt(power / samples.length);
    final rawDbfs = rms <= 0 ? -120.0 : 20 * math.log(rms) / math.ln10;
    _updateNoiseEstimate(rawDbfs);
  }

  void _updateNoiseEstimate(double rawDbfs) {
    _lastRawNoiseDbfs = rawDbfs;
    final calibratedDb = (rawDbfs + userSettings.noiseCalibrationOffset)
        .clamp(30.0, 120.0)
        .toDouble();
    _smoothedNoiseDb = _smoothedNoiseDb == null
        ? calibratedDb
        : _smoothedNoiseDb! * 0.8 + calibratedDb * 0.2;
  }

  Future<void> _enableLiveAnalysis() async {
    final mobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    locationGranted = false;
    sensorsGranted = false;
    locationServiceEnabled = false;
    if (mobile) {
      final locationStatus = await Permission.locationWhenInUse.request();
      final motionStatus = await Permission.sensors.request();
      locationGranted = locationStatus.isGranted;
      sensorsGranted = motionStatus.isGranted;
      locationServiceEnabled = await Geolocator.isLocationServiceEnabled();
    }
    _smoothedNoiseDb = null;
    _lastRawNoiseDbfs = null;
    var microphoneGranted = false;
    var voiceDetectionAvailable = false;
    try {
      microphoneGranted = await _noiseRecorder.hasPermission();
      if (microphoneGranted) {
        if (mobile) {
          if (!_vadInitialized) {
            await _vadHandler.initialize(config: const VadConfig());
            _vadInitialized = true;
          }
          await _vadHandler.start();
          voiceDetectionAvailable = true;
        } else {
          await _noiseRecorder.startStream(
            const RecordConfig(
              encoder: AudioEncoder.pcm16bits,
              sampleRate: 16000,
              numChannels: 1,
            ),
          );
          _noiseSubscription = _noiseRecorder
              .onAmplitudeChanged(const Duration(seconds: 1))
              .listen((amplitude) => _updateNoiseEstimate(amplitude.current));
        }
      }
    } on PlatformException catch (error) {
      microphoneGranted = false;
      if (mounted) {
        setState(
          () => feedback = 'Microphone analysis failed: ${error.message}',
        );
      }
    } on MissingPluginException {
      microphoneGranted = false;
      if (mounted) {
        setState(() => feedback = 'Microphone analysis is unavailable.');
      }
    }

    if (mobile && locationServiceEnabled && locationGranted) {
      _positionSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              distanceFilter: 5,
            ),
          ).listen((position) {
            if (!mounted) return;
            setState(() {
              speedMps = position.speed >= 0 ? position.speed : 0;
            });
            _applyLiveContext();
          });
    }

    motionSensorAvailable = mobile;

    final initialBattery = await _battery.batteryLevel;
    setState(() {
      liveBattery = initialBattery;
      liveMode = true;
      this.microphoneGranted = microphoneGranted;
      speechDetected = false;
      this.voiceDetectionAvailable = voiceDetectionAvailable;
      if (!microphoneGranted) noiseDb = 30;
    });
    _motionSamplesThisSession = 0;
    _lastMotionSessionDuration = Duration.zero;
    _motionSessionStartedAt = DateTime.now();
    _activityClassifier.reset();
    if (motionSensorAvailable) {
      _startAccelerometerStream(
        motionSamplingPeriodForBattery(
          batteryLevel: initialBattery,
          batteryThreshold: userSettings.batteryThreshold,
        ),
      );
    }
    _batteryTimer?.cancel();
    _batteryTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      final level = await _battery.batteryLevel;
      if (!mounted) return;
      setState(() => liveBattery = level);
      _updateMotionSampling();
      _applyLiveContext();
      unawaited(_syncHomeWidget());
    });
    _adaptationTimer?.cancel();
    _adaptationTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _readAndAdapt(),
    );

    setState(() {
      permissionSummary = [
        'Location: ${locationGranted ? 'granted' : 'denied'}',
        'Motion sensors: ${sensorsGranted ? 'granted' : 'denied'}',
        'Microphone: ${microphoneGranted ? 'granted' : 'denied'}',
        'Network: automatic',
        'Battery: automatic',
      ].join(' · ');
      feedback = 'Live analysis started';
    });
    if (defaultTargetPlatform == TargetPlatform.android) {
      if (microphoneGranted || locationGranted) {
        final notificationStatus = await Permission.notification.request();
        if (notificationStatus.isGranted) {
          try {
            await _sensorChannel.invokeMethod<void>(
              'startLiveAnalysisService',
              {'microphone': microphoneGranted, 'location': locationGranted},
            );
            _androidBackgroundSessionEnabled = true;
          } on PlatformException catch (error) {
            setState(
              () => feedback =
                  'Background analysis could not start: ${error.message ?? error.code}',
            );
          } on MissingPluginException {
            setState(
              () => feedback =
                  'Background analysis is unavailable in this Android build.',
            );
          }
        } else {
          setState(
            () => feedback = 'Live analysis is active, but background operation needs notification permission.',
          );
        }
      } else {
        setState(
          () => feedback = 'Live analysis is active. Grant microphone or location access to keep it running in the background.',
        );
      }
    }
    _recordEvent('Live device analysis enabled');
    await _syncHomeWidget(force: true);
  }

  Future<void> _readAndAdapt() async {
    if (!liveMode) return;
    final wasLoud = _loudEnvironment;
    final noise = _smoothedNoiseDb ?? noiseDb;
    final releaseThreshold = userSettings.noiseThreshold - 4;
    final noiseThreshold = _loudEnvironment
        ? releaseThreshold
        : userSettings.noiseThreshold;
    final loud = noise >= noiseThreshold && !_scheduledModeActive;
    final baselineEvaluation = activeBatteryEvaluation?.mode == 'baseline';
    final noiseTarget = userSettings.noisyVolumeTarget;
    var light = ambientLightLux;
    var lightTarget = adaptiveBrightness;
    var actualVolume = adaptiveVolume;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final snapshot = await _sensorChannel
            .invokeMethod<Map<Object?, Object?>>('getSensorSnapshot');
        var hasLightReading = false;
        if (snapshot != null) {
          light = (snapshot['lightLux'] as num?)?.toDouble() ?? light;
          lightSensorAvailable = (snapshot['hasLightSensor'] as bool?) ?? false;
          hasLightReading = (snapshot['hasLightReading'] as bool?) ?? false;
        }
        final batteryResponse = batteryResponseFor(
          batteryLevel: liveBattery,
          batteryThreshold: userSettings.batteryThreshold,
          ambientLightLux: light,
          lightSensorAvailable: lightSensorAvailable,
        );
        if (!baselineEvaluation &&
            userSettings.automaticFlashlightEnabled &&
            batteryResponse.allowAutomaticFlashlight &&
            lightSensorAvailable &&
            hasLightReading) {
          final shouldEnable = _flashlightActive ? light <= 3 : light <= 1;
          if (shouldEnable != _flashlightActive) {
            await _setFlashlight(shouldEnable);
            if (mounted) {
              setState(
                () => feedback = shouldEnable
                    ? 'Flashlight enabled in complete darkness.'
                    : 'Flashlight disabled because the area is brighter.',
              );
            }
          }
        } else if (_flashlightActive) {
          await _setFlashlight(false);
        }
        if (batteryResponse.brightnessTarget != null) {
          lightTarget = batteryResponse.brightnessTarget!;
        }
        if (!baselineEvaluation &&
            batteryResponse.allowNoiseVolumeBoost &&
            loud) {
          actualVolume =
              await _sensorChannel.invokeMethod<int>('setVolume', {
                'value': noiseTarget,
              }) ??
              noiseTarget;
          _noiseVolumeBoostActive = true;
        } else if (!baselineEvaluation && _noiseVolumeBoostActive) {
          actualVolume =
              await _sensorChannel.invokeMethod<int>('restoreVolumes') ??
              adaptiveVolume;
          _noiseVolumeBoostActive = false;
        }
        if (!baselineEvaluation && batteryResponse.brightnessTarget != null) {
          await _sensorChannel.invokeMethod<bool>('setBrightness', {
            'value': lightTarget,
          });
          _lowBatteryBrightnessApplied = batteryResponse.lowBattery;
        } else if (!baselineEvaluation && _lowBatteryBrightnessApplied) {
          await _sensorChannel.invokeMethod<bool>('resetSystemAdaptation');
          _lowBatteryBrightnessApplied = false;
        }
      }

      if (!mounted) return;
      if (loud &&
          !_loudEnvironment &&
          !baselineEvaluation &&
          userSettings.hapticsEnabled &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS)) {
        await _playHapticCue();
      }
      setState(() {
        noiseDb = noise;
        ambientLightLux = light;
        if (defaultTargetPlatform == TargetPlatform.android) {
          adaptiveVolume = actualVolume;
        }
        adaptiveBrightness = lightTarget;
        _loudEnvironment = loud;
      });
      if (loud && !wasLoud) {
        _recordEvent('Loud environment detected; alert adaptation enabled');
      }
      _recordAnalyticsSample();
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => feedback =
              error.message ??
              'A sensor or system control is unavailable (${error.code}).',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => feedback = 'System volume and light controls are unavailable on this device.',
        );
      }
    }
  }

  Future<void> _stopLiveAnalysis() async {
    await _finishBatteryEvaluation(updateSampling: false);
    await _accelerometerSubscription?.cancel();
    await _positionSubscription?.cancel();
    _batteryTimer?.cancel();
    _adaptationTimer?.cancel();
    if (microphoneGranted) {
      if (voiceDetectionAvailable) {
        _vadHandler.stop();
      } else {
        await _noiseSubscription?.cancel();
        await _noiseRecorder.stop();
      }
    }
    if (_motionSessionStartedAt != null) {
      _lastMotionSessionDuration = DateTime.now().difference(
        _motionSessionStartedAt!,
      );
      _motionSessionStartedAt = null;
    }
    String? cleanupFeedback;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        await _sensorChannel.invokeMethod<int>('restoreVolumes');
        _noiseVolumeBoostActive = false;
        await _sensorChannel.invokeMethod<bool>('resetSystemAdaptation');
        _lowBatteryBrightnessApplied = false;
      }
    } on PlatformException catch (error) {
      cleanupFeedback =
          error.message ?? 'Some device settings could not be restored.';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        await _sensorChannel.invokeMethod<void>('stopLiveAnalysisService');
        _androidBackgroundSessionEnabled = false;
      } on PlatformException catch (error) {
        cleanupFeedback ??=
            error.message ?? 'The background analysis service could not stop.';
      } on MissingPluginException {
        cleanupFeedback ??= 'The background analysis service is unavailable.';
      }
    }
    if (defaultTargetPlatform == TargetPlatform.android && _flashlightActive) {
      try {
        await _setFlashlight(false);
      } on PlatformException catch (error) {
        cleanupFeedback =
            error.message ?? 'The flashlight could not be turned off.';
      } on MissingPluginException {
        cleanupFeedback = 'Flashlight controls are unavailable in this build.';
      }
    }
    setState(() {
      liveMode = false;
      speechDetected = false;
      voiceDetectionAvailable = false;
      _loudEnvironment = false;
      feedback = cleanupFeedback ?? 'Live analysis paused';
    });
    _recordEvent('Live device analysis paused');
    _activityClassifier.reset();
    await _syncHomeWidget(force: true);
  }

  void _applyLiveContext() {
    if (!liveMode) return;
    final id = _activityClassifier.update(
      motionSensorAvailable: motionSensorAvailable,
      speedMps: speedMps,
      motionMagnitude: motionMagnitude,
      focusMode: userSettings.focusModeEnabled,
    );
    final correctedId = corrections[_contextSignature()] ?? id;
    if (currentId == correctedId) return;
    setState(() {
      currentId = correctedId;
      selectedId = correctedId;
      feedback = 'Surroundings changed · $correctedId context applied';
    });
    _recordEvent('Live context changed to $correctedId');
    unawaited(_syncHomeWidget(force: true));
  }

  void _simulateScenario(Scenario selected) {
    setState(() {
      feedback =
          'Simulated ${selected.activity} context; device state and live readings are unchanged.';
    });
    _recordEvent('Scenario simulated: ${selected.activity}');
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 850;
    final motionSessionDuration = _motionSessionStartedAt == null
        ? _lastMotionSessionDuration
        : DateTime.now().difference(_motionSessionStartedAt!);
    final batteryRuntimeComparison = compareBatteryRuntime(
      sessions: batteryEvaluationSessions,
      currentBatteryPercent: liveBattery,
    );
    final selectedContext = scenarioById(currentId, customScenarios);
    final current = liveMode
        ? Scenario(
            selectedContext.id,
            '${selectedContext.activity} · $liveBattery% battery',
            motionSensorAvailable ||
                    liveBattery <= userSettings.batteryThreshold ||
                    liveNetwork.toLowerCase().contains('offline')
                ? selectedContext.activity
                : 'Monitoring',
            noiseDb >= userSettings.noiseThreshold ? 'Noisy' : 'Quiet',
            liveBattery,
            liveNetwork,
            !motionSensorAvailable
                ? 'Unavailable'
                : speedMps > 4.5
                ? 'High'
                : motionMagnitude < 18
                ? 'Low'
                : 'High',
            activityConfidence(
              activity: selectedContext.id,
              motionSensorAvailable: motionSensorAvailable,
              speedMps: speedMps,
              motionMagnitude: motionMagnitude,
              focusMode: userSettings.focusModeEnabled,
            ),
            'Context inferred from live device signals.',
          )
        : selectedContext;
    return Scaffold(
      body: CustomPaint(
        painter: const DraftingGridPainter(),
        child: SafeArea(
          child: Row(
            children: [
              if (wide)
                SideRail(
                  screen: screen,
                  onSelected: (value) => setState(() => screen = value),
                ),
              Expanded(
                child: Column(
                  children: [
                    Header(screen: screen, wide: wide),
                    Expanded(
                      child: SingleChildScrollView(
                        key: PageStorageKey<Screen>(screen),
                        padding: EdgeInsets.fromLTRB(
                          wide ? 28 : 16,
                          wide ? 26 : 18,
                          wide ? 28 : 16,
                          32,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 320),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, .015),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: KeyedSubtree(
                            key: ValueKey(screen),
                            child: PageBody(
                              screen: screen,
                              scenario: current,
                              selectedId: selectedId,
                              feedback: feedback,
                              events: events,
                              scenarios: [...scenarios, ...customScenarios],
                              analyticsSamples: analyticsSamples,
                              batteryEvaluationSessions:
                                  batteryEvaluationSessions,
                              activeBatteryEvaluation: activeBatteryEvaluation,
                              batteryRuntimeComparison:
                                  batteryRuntimeComparison,
                              userSettings: userSettings,
                              microphoneGranted: microphoneGranted,
                              speechDetected: speechDetected,
                              voiceDetectionAvailable: voiceDetectionAvailable,
                              motionSensorAvailable: motionSensorAvailable,
                              healthStatus: healthStatus,
                              healthLoading: healthLoading,
                              notificationAccessEnabled:
                                  notificationAccessEnabled,
                              priorityContacts: priorityContacts,
                              priorityApps: priorityApps,
                              heartRateBpm: heartRateBpm,
                              healthSteps: healthSteps,
                              activeCalories: activeCalories,
                              bloodOxygenPercent: bloodOxygenPercent,
                              sleepSessionMinutes: sleepSessionMinutes,
                              canCalibrateNoise:
                                  liveMode &&
                                  microphoneGranted &&
                                  _lastRawNoiseDbfs != null,
                              onNavigate: (value) =>
                                  setState(() => screen = value),
                              onScenarioSelected: (value) =>
                                  setState(() => selectedId = value),
                              onSimulateScenario: _simulateScenario,
                              onCorrectContext: _correctContext,
                              onAddScenario: _addCustomScenario,
                              onClearData: _clearLocalData,
                              onSettingsChanged: _updateSettings,
                              onExport: _exportAnalytics,
                              onReadHealth: _readHealthData,
                              onCalibrateNoise: _calibrateNoise,
                              onTestHaptics: _testHaptics,
                              onAutomaticFlashlightChanged:
                                  _setAutomaticFlashlight,
                              onLoadPriorityContacts: _loadPriorityContacts,
                              onLoadEmergencyContacts: _loadEmergencyContacts,
                              onLoadPriorityApps: _loadPriorityApps,
                              onOpenNotificationAccessSettings:
                                  _openNotificationAccessSettings,
                              liveMode: liveMode,
                              liveBattery: liveBattery,
                              liveNetwork: liveNetwork,
                              motionMagnitude: motionMagnitude,
                              motionSampleCount: _motionSamplesThisSession,
                              motionSamplingPeriod: _motionSamplingPeriod,
                              motionSessionDuration: motionSessionDuration,
                              flashlightActive: _flashlightActive,
                              ambientLightLux: ambientLightLux,
                              lightSensorAvailable: lightSensorAvailable,
                              noiseDb: noiseDb,
                              adaptiveVolume: adaptiveVolume,
                              adaptiveBrightness: adaptiveBrightness,
                              permissionSummary: permissionSummary,
                              onToggleLive: liveMode
                                  ? _stopLiveAnalysis
                                  : _enableLiveAnalysis,
                              onStartBatteryEvaluation: _startBatteryEvaluation,
                              onStopBatteryEvaluation: _stopBatteryEvaluation,
                              onLowHeartRate: _handleLowHeartRate,
                              onShowWalkthrough: () => unawaited(
                                _showWalkthroughIfNeeded(force: true),
                              ),
                              onShowSectionHelp: () =>
                                  unawaited(_showSectionHelp()),
                              liveSessionDuration: motionSessionDuration,
                              sampleCount: analyticsSamples.length,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: switch (screen) {
                Screen.overview => 0,
                Screen.sensors => 1,
                Screen.policy => 2,
                _ => 3,
              },
              onDestinationSelected: (index) => setState(
                () => screen = [
                  Screen.overview,
                  Screen.sensors,
                  Screen.policy,
                  Screen.settings,
                ][index],
              ),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  label: 'Home',
                ),
                NavigationDestination(
                  icon: Icon(Icons.sensors),
                  label: 'Sensors',
                ),
                NavigationDestination(icon: Icon(Icons.tune), label: 'Policy'),
                NavigationDestination(
                  icon: Icon(Icons.more_horiz),
                  label: 'More',
                ),
              ],
            ),
    );
  }
}

class SideRail extends StatelessWidget {
  const SideRail({required this.screen, required this.onSelected, super.key});
  final Screen screen;
  final ValueChanged<Screen> onSelected;
  static const items = <(Screen, String, IconData)>[
    (Screen.overview, 'Overview', Icons.home_outlined),
    (Screen.sensors, 'Sensor monitor', Icons.sensors),
    (Screen.classification, 'Classification', Icons.document_scanner_outlined),
    (Screen.policy, 'Policy engine', Icons.tune),
    (Screen.adaptive, 'Adaptive behavior', Icons.bolt_outlined),
    (Screen.resources, 'Resource monitor', Icons.speed),
    (Screen.simulation, 'Scenario lab', Icons.play_circle_outline),
    (Screen.timeline, 'Event timeline', Icons.schedule),
    (Screen.analytics, 'Analytics', Icons.bar_chart),
    (Screen.settings, 'Settings & data', Icons.settings_outlined),
  ];
  @override
  Widget build(BuildContext context) => Container(
    width: 250,
    decoration: const BoxDecoration(
      color: AdaptixPalette.paper,
      border: Border(right: BorderSide(color: AdaptixPalette.rule)),
    ),
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Brand(),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 28, 12, 8),
          child: DraftingLabel('Field index', color: AdaptixPalette.mutedInk),
        ),
        Expanded(
          child: ListView(
            children: items.indexed
                .map(
                  (entry) => ListTile(
                    selectedTileColor: AdaptixPalette.accentWash,
                    selectedColor: AdaptixPalette.accent,
                    leading: Icon(entry.$2.$3, size: 20),
                    title: Text(
                      entry.$2.$2,
                      style: const TextStyle(fontSize: 13),
                    ),
                    trailing: Text(
                      '${entry.$1 + 1}'.padLeft(2, '0'),
                      style: const TextStyle(
                        color: AdaptixPalette.mutedInk,
                        fontFamily: 'monospace',
                        fontSize: 10,
                      ),
                    ),
                    selected: screen == entry.$2.$1,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(3)),
                    ),
                    onTap: () => onSelected(entry.$2.$1),
                  ),
                )
                .toList(),
          ),
        ),
        const Text(
          'ADAPTIVE SYSTEMS\nSignals in · decisions out',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            height: 1.65,
            color: AdaptixPalette.mutedInk,
          ),
        ),
      ],
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({this.compact = false, super.key});
  final bool compact;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      const AdaptixGlyph(size: 40),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Adaptix',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            if (!compact)
              const Text(
                'CONTEXT / DEVICE SYSTEMS',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 7,
                  letterSpacing: .5,
                  color: Colors.black54,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class Header extends StatelessWidget {
  const Header({required this.screen, required this.wide, super.key});
  final Screen screen;
  final bool wide;
  @override
  Widget build(BuildContext context) => Container(
    height: wide ? 74 : 62,
    padding: EdgeInsets.symmetric(horizontal: wide ? 28 : 16),
    decoration: const BoxDecoration(
      color: AdaptixPalette.paper,
      border: Border(bottom: BorderSide(color: AdaptixPalette.ink, width: 0.8)),
    ),
    child: Row(
      children: [
        if (!wide) const Expanded(child: Brand(compact: true)),
        if (wide)
          Expanded(
            child: Text(
              'ADAPTIX    /    ${screenTitle(screen).toUpperCase()}',
              style: const TextStyle(
                color: AdaptixPalette.ink,
                fontFamily: 'monospace',
                fontSize: 11,
                letterSpacing: 0.4,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        Chip(
          visualDensity: VisualDensity.compact,
          avatar: const Icon(
            Icons.circle,
            size: 7,
            color: AdaptixPalette.accent,
          ),
          label: Text(
            wide ? 'DRG. AD-001 / REV A' : 'FIG. AD-01',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 9,
              color: AdaptixPalette.accent,
            ),
          ),
        ),
      ],
    ),
  );
}

String screenTitle(Screen screen) => [
  'Context overview',
  'Sensor monitor',
  'Context classification',
  'Dynamic policy engine',
  'Adaptive behavior',
  'Resource monitor',
  'Scenario lab',
  'Event timeline',
  'Analytics',
  'Settings & data',
][screen.index];
String screenDescription(Screen screen) => [
  'A live snapshot of device signals and the policy currently in effect.',
  'Live sensor readings, adaptation outputs, and system changes in real time.',
  'How device signals become a context and a confidence score.',
  'Resource decisions generated for the current context.',
  'A side-by-side view of default and context-aware app behavior.',
  'Compare the live resource signals available on this device.',
  'Test built-in or custom contexts without changing live device signals.',
  'A searchable local record of context changes and policy actions.',
  'Measured sensor trends collected during live analysis.',
  'Personalize rules, schedules, privacy, and saved data.',
][screen.index];

String _sectionHelpText(Screen section) => switch (section) {
  Screen.overview => 'This is your live dashboard. The readings are examples until you start analysis. While it is running, the card shows current battery, network, estimated noise, session length, and saved sample count. Use Sensors or Analytics to inspect more detail.',
  Screen.sensors => 'Start or stop live analysis here. Sensor cards show what the device can currently provide; unavailable readings are not replaced with sample values. Microphone-based noise and voice activity are analyzed on-device and are not transcribed.',
  Screen.classification => 'Classification explains how available motion and location signals map to a context. The confidence score describes the classifier output, not certainty about your activity. Use the correction controls when a context is wrong.',
  Screen.policy => 'Policy engine lists the decisions for the selected context. Thresholds and quiet hours can change these recommendations; system-wide actions are only applied where the platform allows them.',
  Screen.adaptive => 'Adaptive behavior compares the default and context-aware responses. The screen distinguishes controls that Adaptix can apply from recommendations that remain informational.',
  Screen.resources => 'Resource monitor reports observed callbacks, sampling cadence, battery samples, and context transitions. These measurements help compare runs but do not by themselves prove battery or performance savings.',
  Screen.simulation => 'Scenario Lab changes example inputs so you can preview policy differences. Simulated values never change the phone, live readings, or measured analytics.',
  Screen.timeline => 'Event timeline contains locally stored context and policy events. Use its clear action to remove the event history from this device.',
  Screen.analytics => 'Analytics uses measured samples collected while live analysis is active. Export CSV to share the measurements. Battery comparisons need sufficiently long baseline and adaptive sessions.',
  Screen.settings => 'Settings contains thresholds, quiet hours, privacy options, connected-device controls, and local-data actions. Review permission descriptions before enabling optional features.',
};

class PageBody extends StatelessWidget {
  const PageBody({
    required this.screen,
    required this.scenario,
    required this.selectedId,
    required this.feedback,
    required this.events,
    required this.scenarios,
    required this.analyticsSamples,
    required this.batteryEvaluationSessions,
    required this.activeBatteryEvaluation,
    required this.batteryRuntimeComparison,
    required this.userSettings,
    required this.microphoneGranted,
    required this.speechDetected,
    required this.voiceDetectionAvailable,
    required this.motionSensorAvailable,
    required this.healthStatus,
    required this.healthLoading,
    required this.notificationAccessEnabled,
    required this.priorityContacts,
    required this.priorityApps,
    required this.heartRateBpm,
    required this.healthSteps,
    required this.activeCalories,
    required this.bloodOxygenPercent,
    required this.sleepSessionMinutes,
    required this.canCalibrateNoise,
    required this.onNavigate,
    required this.onScenarioSelected,
    required this.onSimulateScenario,
    required this.onStartBatteryEvaluation,
    required this.onStopBatteryEvaluation,
    required this.onCorrectContext,
    required this.onAddScenario,
    required this.onClearData,
    required this.onSettingsChanged,
    required this.onExport,
    required this.onReadHealth,
    required this.onCalibrateNoise,
    required this.onTestHaptics,
    required this.onAutomaticFlashlightChanged,
    required this.onLoadPriorityContacts,
    required this.onLoadEmergencyContacts,
    required this.onLoadPriorityApps,
    required this.onOpenNotificationAccessSettings,
    required this.liveMode,
    required this.liveBattery,
    required this.liveNetwork,
    required this.motionMagnitude,
    required this.motionSampleCount,
    required this.motionSamplingPeriod,
    required this.motionSessionDuration,
    required this.flashlightActive,
    required this.ambientLightLux,
    required this.lightSensorAvailable,
    required this.noiseDb,
    required this.adaptiveVolume,
    required this.adaptiveBrightness,
    required this.permissionSummary,
    required this.onToggleLive,
    required this.onLowHeartRate,
    required this.onShowWalkthrough,
    required this.onShowSectionHelp,
    required this.liveSessionDuration,
    required this.sampleCount,
    super.key,
  });
  final Screen screen;
  final Scenario scenario;
  final String selectedId, feedback;
  final List<String> events;
  final List<Scenario> scenarios;
  final List<AnalyticsSample> analyticsSamples;
  final List<BatteryEvaluationSession> batteryEvaluationSessions;
  final BatteryEvaluationSession? activeBatteryEvaluation;
  final BatteryRuntimeComparison? batteryRuntimeComparison;
  final UserSettings userSettings;
  final bool microphoneGranted;
  final bool speechDetected;
  final bool voiceDetectionAvailable;
  final bool motionSensorAvailable;
  final String healthStatus;
  final bool healthLoading;
  final bool notificationAccessEnabled;
  final List<PriorityContact> priorityContacts;
  final List<PriorityApp> priorityApps;
  final double? heartRateBpm;
  final int? healthSteps;
  final double? activeCalories;
  final double? bloodOxygenPercent;
  final int? sleepSessionMinutes;
  final bool canCalibrateNoise;
  final ValueChanged<Screen> onNavigate;
  final ValueChanged<String> onScenarioSelected;
  final ValueChanged<Scenario> onSimulateScenario;
  final ValueChanged<String> onStartBatteryEvaluation;
  final VoidCallback onStopBatteryEvaluation;
  final ValueChanged<String> onCorrectContext;
  final ValueChanged<Scenario> onAddScenario;
  final VoidCallback onClearData;
  final VoidCallback onSettingsChanged;
  final VoidCallback onExport;
  final VoidCallback onReadHealth;
  final ValueChanged<double> onCalibrateNoise;
  final VoidCallback onTestHaptics;
  final ValueChanged<bool> onAutomaticFlashlightChanged;
  final Future<List<PriorityContact>> Function() onLoadPriorityContacts;
  final Future<List<EmergencyContact>> Function() onLoadEmergencyContacts;
  final Future<List<PriorityApp>> Function() onLoadPriorityApps;
  final VoidCallback onOpenNotificationAccessSettings;
  final bool liveMode;
  final int liveBattery;
  final String liveNetwork;
  final double motionMagnitude;
  final int motionSampleCount;
  final Duration motionSamplingPeriod;
  final Duration motionSessionDuration;
  final bool flashlightActive;
  final double ambientLightLux;
  final bool lightSensorAvailable;
  final double noiseDb;
  final int adaptiveVolume;
  final double adaptiveBrightness;
  final String permissionSummary;
  final VoidCallback onToggleLive;
  final ValueChanged<int> onLowHeartRate;
  final VoidCallback onShowWalkthrough;
  final VoidCallback onShowSectionHelp;
  final Duration liveSessionDuration;
  final int sampleCount;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1250),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: DraftingLabel(
                  '${(screen.index + 1).toString().padLeft(2, '0')} / ${screenTitle(screen)}',
                ),
              ),
              DraftingLabel(
                'FIG. ${(screen.index + 1).toString().padLeft(2, '0')}',
                color: AdaptixPalette.mutedInk,
              ),
              IconButton(
                tooltip: 'Help with this section',
                onPressed: onShowSectionHelp,
                icon: const Icon(Icons.help_outline),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            screenTitle(screen),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 7),
          Text(
            screenDescription(screen),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: Container(height: 1, color: AdaptixPalette.ink)),
              const SizedBox(width: 8),
              Container(width: 7, height: 7, color: AdaptixPalette.accent),
            ],
          ),
          const SizedBox(height: 22),
          if (screen == Screen.overview &&
              MediaQuery.sizeOf(context).width <= 520) ...[
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => onNavigate(Screen.simulation),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Scenario lab'),
              ),
            ),
            const SizedBox(height: 12),
          ],
          ScreenView(
            screen: screen,
            scenario: scenario,
            selectedId: selectedId,
            feedback: feedback,
            events: events,
            scenarios: scenarios,
            analyticsSamples: analyticsSamples,
            batteryEvaluationSessions: batteryEvaluationSessions,
            activeBatteryEvaluation: activeBatteryEvaluation,
            batteryRuntimeComparison: batteryRuntimeComparison,
            userSettings: userSettings,
            microphoneGranted: microphoneGranted,
            speechDetected: speechDetected,
            voiceDetectionAvailable: voiceDetectionAvailable,
            motionSensorAvailable: motionSensorAvailable,
            healthStatus: healthStatus,
            healthLoading: healthLoading,
            notificationAccessEnabled: notificationAccessEnabled,
            priorityContacts: priorityContacts,
            priorityApps: priorityApps,
            heartRateBpm: heartRateBpm,
            healthSteps: healthSteps,
            activeCalories: activeCalories,
            bloodOxygenPercent: bloodOxygenPercent,
            sleepSessionMinutes: sleepSessionMinutes,
            canCalibrateNoise: canCalibrateNoise,
            onNavigate: onNavigate,
            onScenarioSelected: onScenarioSelected,
            onSimulateScenario: onSimulateScenario,
            onStartBatteryEvaluation: onStartBatteryEvaluation,
            onStopBatteryEvaluation: onStopBatteryEvaluation,
            onCorrectContext: onCorrectContext,
            onAddScenario: onAddScenario,
            onClearData: onClearData,
            onSettingsChanged: onSettingsChanged,
            onExport: onExport,
            onReadHealth: onReadHealth,
            onCalibrateNoise: onCalibrateNoise,
            onTestHaptics: onTestHaptics,
            onAutomaticFlashlightChanged: onAutomaticFlashlightChanged,
            onLoadPriorityContacts: onLoadPriorityContacts,
            onLoadEmergencyContacts: onLoadEmergencyContacts,
            onLoadPriorityApps: onLoadPriorityApps,
            onOpenNotificationAccessSettings: onOpenNotificationAccessSettings,
            liveMode: liveMode,
            liveBattery: liveBattery,
            liveNetwork: liveNetwork,
            motionMagnitude: motionMagnitude,
            motionSampleCount: motionSampleCount,
            motionSamplingPeriod: motionSamplingPeriod,
            motionSessionDuration: motionSessionDuration,
            flashlightActive: flashlightActive,
            ambientLightLux: ambientLightLux,
            lightSensorAvailable: lightSensorAvailable,
            noiseDb: noiseDb,
            adaptiveVolume: adaptiveVolume,
            adaptiveBrightness: adaptiveBrightness,
            permissionSummary: permissionSummary,
            onToggleLive: onToggleLive,
            onLowHeartRate: onLowHeartRate,
            onShowWalkthrough: onShowWalkthrough,
            liveSessionDuration: liveSessionDuration,
            sampleCount: sampleCount,
          ),
        ],
      ),
    ),
  );
}

class ScreenView extends StatelessWidget {
  const ScreenView({
    required this.screen,
    required this.scenario,
    required this.selectedId,
    required this.feedback,
    required this.events,
    required this.scenarios,
    required this.analyticsSamples,
    required this.batteryEvaluationSessions,
    required this.activeBatteryEvaluation,
    required this.batteryRuntimeComparison,
    required this.userSettings,
    required this.microphoneGranted,
    required this.speechDetected,
    required this.voiceDetectionAvailable,
    required this.motionSensorAvailable,
    required this.healthStatus,
    required this.healthLoading,
    required this.notificationAccessEnabled,
    required this.priorityContacts,
    required this.priorityApps,
    required this.heartRateBpm,
    required this.healthSteps,
    required this.activeCalories,
    required this.bloodOxygenPercent,
    required this.sleepSessionMinutes,
    required this.canCalibrateNoise,
    required this.onNavigate,
    required this.onScenarioSelected,
    required this.onSimulateScenario,
    required this.onStartBatteryEvaluation,
    required this.onStopBatteryEvaluation,
    required this.onCorrectContext,
    required this.onAddScenario,
    required this.onClearData,
    required this.onSettingsChanged,
    required this.onExport,
    required this.onReadHealth,
    required this.onCalibrateNoise,
    required this.onTestHaptics,
    required this.onAutomaticFlashlightChanged,
    required this.onLoadPriorityContacts,
    required this.onLoadEmergencyContacts,
    required this.onLoadPriorityApps,
    required this.onOpenNotificationAccessSettings,
    required this.liveMode,
    required this.liveBattery,
    required this.liveNetwork,
    required this.motionMagnitude,
    required this.motionSampleCount,
    required this.motionSamplingPeriod,
    required this.motionSessionDuration,
    required this.flashlightActive,
    required this.ambientLightLux,
    required this.lightSensorAvailable,
    required this.noiseDb,
    required this.adaptiveVolume,
    required this.adaptiveBrightness,
    required this.permissionSummary,
    required this.onToggleLive,
    required this.onLowHeartRate,
    required this.onShowWalkthrough,
    required this.liveSessionDuration,
    required this.sampleCount,
    super.key,
  });

  final Screen screen;
  final Scenario scenario;
  final String selectedId, feedback;
  final List<String> events;
  final List<Scenario> scenarios;
  final List<AnalyticsSample> analyticsSamples;
  final List<BatteryEvaluationSession> batteryEvaluationSessions;
  final BatteryEvaluationSession? activeBatteryEvaluation;
  final BatteryRuntimeComparison? batteryRuntimeComparison;
  final UserSettings userSettings;
  final bool microphoneGranted, speechDetected, voiceDetectionAvailable;
  final bool motionSensorAvailable, healthLoading, notificationAccessEnabled;
  final List<PriorityContact> priorityContacts;
  final List<PriorityApp> priorityApps;
  final String healthStatus;
  final double? heartRateBpm, activeCalories;
  final double? bloodOxygenPercent;
  final int? healthSteps;
  final int? sleepSessionMinutes;
  final bool canCalibrateNoise;
  final ValueChanged<Screen> onNavigate;
  final ValueChanged<String> onScenarioSelected, onCorrectContext;
  final ValueChanged<Scenario> onAddScenario;
  final VoidCallback onClearData, onSettingsChanged, onExport;
  final ValueChanged<Scenario> onSimulateScenario;
  final ValueChanged<String> onStartBatteryEvaluation;
  final VoidCallback onStopBatteryEvaluation;
  final VoidCallback onReadHealth,
      onTestHaptics,
      onOpenNotificationAccessSettings;
  final ValueChanged<double> onCalibrateNoise;
  final ValueChanged<bool> onAutomaticFlashlightChanged;
  final Future<List<PriorityContact>> Function() onLoadPriorityContacts;
  final Future<List<EmergencyContact>> Function() onLoadEmergencyContacts;
  final Future<List<PriorityApp>> Function() onLoadPriorityApps;
  final bool liveMode;
  final int liveBattery;
  final String liveNetwork;
  final double motionMagnitude, ambientLightLux, noiseDb, adaptiveBrightness;
  final int motionSampleCount;
  final Duration motionSamplingPeriod, motionSessionDuration;
  final bool flashlightActive;
  final bool lightSensorAvailable;
  final int adaptiveVolume;
  final String permissionSummary;
  final VoidCallback onToggleLive;
  final ValueChanged<int> onLowHeartRate;
  final VoidCallback onShowWalkthrough;
  final Duration liveSessionDuration;
  final int sampleCount;

  @override
  Widget build(BuildContext context) {
    switch (screen) {
      case Screen.overview:
        return Overview(
          scenario: scenario,
          batteryThreshold: userSettings.batteryThreshold,
          quietHoursActive: userSettings.quietHoursActive,
          liveMode: liveMode,
          liveBattery: liveBattery,
          liveNetwork: liveNetwork,
          noiseDb: noiseDb,
          noiseThreshold: userSettings.noiseThreshold,
          motionMagnitude: motionMagnitude,
          microphoneGranted: microphoneGranted,
          healthStatus: healthStatus,
          healthLoading: healthLoading,
          heartRateBpm: heartRateBpm,
          healthSteps: healthSteps,
          activeCalories: activeCalories,
          bloodOxygenPercent: bloodOxygenPercent,
          sleepSessionMinutes: sleepSessionMinutes,
          liveSessionDuration: liveSessionDuration,
          sampleCount: sampleCount,
          onReadHealth: onReadHealth,
          motionSensorAvailable: motionSensorAvailable,
          onToggleLive: onToggleLive,
          onNavigate: onNavigate,
        );
      case Screen.sensors:
        return LiveSensorsView(
          scenario: scenario,
          batteryThreshold: userSettings.batteryThreshold,
          noiseThreshold: userSettings.noiseThreshold,
          hapticsEnabled: userSettings.hapticsEnabled,
          quietHoursActive: userSettings.quietHoursActive,
          microphoneGranted: microphoneGranted,
          speechDetected: speechDetected,
          voiceDetectionAvailable: voiceDetectionAvailable,
          motionSensorAvailable: motionSensorAvailable,
          liveMode: liveMode,
          liveBattery: liveBattery,
          liveNetwork: liveNetwork,
          motionMagnitude: motionMagnitude,
          ambientLightLux: ambientLightLux,
          lightSensorAvailable: lightSensorAvailable,
          noiseDb: noiseDb,
          adaptiveVolume: adaptiveVolume,
          adaptiveBrightness: adaptiveBrightness,
          feedback: feedback,
          events: events,
          permissionSummary: permissionSummary,
          onToggleLive: onToggleLive,
          onLowHeartRate: onLowHeartRate,
        );
      case Screen.classification:
        return Classification(
          scenario: scenario,
          scenarios: scenarios,
          liveMode: liveMode,
          onCorrection: onCorrectContext,
        );
      case Screen.policy:
        return PolicyView(
          scenario: scenario,
          batteryThreshold: userSettings.batteryThreshold,
          quietHoursActive: userSettings.quietHoursActive,
          liveMode: liveMode,
        );
      case Screen.adaptive:
        return Adaptive(
          scenario: scenario,
          liveMode: liveMode,
          quietHoursActive: userSettings.quietHoursActive,
          batteryThreshold: userSettings.batteryThreshold,
          noiseThreshold: userSettings.noiseThreshold,
          noisyVolumeTarget: userSettings.noisyVolumeTarget,
          hapticsEnabled: userSettings.hapticsEnabled,
          automaticFlashlightEnabled: userSettings.automaticFlashlightEnabled,
          flashlightActive: flashlightActive,
          baselineEvaluation: activeBatteryEvaluation?.mode == 'baseline',
          motionSensorAvailable: motionSensorAvailable,
          lightSensorAvailable: lightSensorAvailable,
          adaptiveVolume: adaptiveVolume,
          adaptiveBrightness: adaptiveBrightness,
          motionSamplingPeriod: motionSamplingPeriod,
        );
      case Screen.resources:
        return Resources(
          scenario: scenario,
          samples: analyticsSamples,
          liveMode: liveMode,
          motionSampleCount: motionSampleCount,
          motionSamplingPeriod: motionSamplingPeriod,
          motionSessionDuration: motionSessionDuration,
        );
      case Screen.simulation:
        return SimulationView(
          scenario: scenario,
          selectedId: selectedId,
          scenarios: scenarios,
          feedback: feedback,
          onSelected: onScenarioSelected,
          onSimulate: onSimulateScenario,
          onAddScenario: onAddScenario,
          noiseThreshold: userSettings.noiseThreshold,
          batteryThreshold: userSettings.batteryThreshold,
          liveMode: liveMode,
        );
      case Screen.timeline:
        return TimelineView(events: events, onClear: onClearData);
      case Screen.analytics:
        return AnalyticsView(
          samples: analyticsSamples,
          evaluationSessions: batteryEvaluationSessions,
          activeEvaluation: activeBatteryEvaluation,
          runtimeComparison: batteryRuntimeComparison,
          liveMode: liveMode,
          liveBattery: liveBattery,
          onExport: onExport,
          onStartEvaluation: onStartBatteryEvaluation,
          onStopEvaluation: onStopBatteryEvaluation,
        );
      case Screen.settings:
        return SettingsView(
          settings: userSettings,
          permissionSummary: permissionSummary,
          feedback: feedback,
          onChanged: onSettingsChanged,
          onClearData: onClearData,
          onExport: onExport,
          onNavigate: onNavigate,
          liveMode: liveMode,
          canCalibrateNoise: canCalibrateNoise,
          noiseDb: noiseDb,
          onCalibrateNoise: onCalibrateNoise,
          onTestHaptics: onTestHaptics,
          onAutomaticFlashlightChanged: onAutomaticFlashlightChanged,
          notificationAccessEnabled: notificationAccessEnabled,
          priorityContacts: priorityContacts,
          priorityApps: priorityApps,
          onLoadPriorityContacts: onLoadPriorityContacts,
          onLoadEmergencyContacts: onLoadEmergencyContacts,
          onLoadPriorityApps: onLoadPriorityApps,
          onOpenNotificationAccessSettings: onOpenNotificationAccessSettings,
          onShowWalkthrough: onShowWalkthrough,
        );
    }
  }
}
