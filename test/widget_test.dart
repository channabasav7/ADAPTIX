// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:contextos_flutter/main.dart';
import 'package:contextos_flutter/screens/analytics_screen.dart';
import 'package:contextos_flutter/screens/adaptive_screen.dart';
import 'package:contextos_flutter/screens/scenario_lab_screen.dart';
import 'package:contextos_flutter/screens/resources_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'adaptix.walkthroughComplete': true,
    });
  });

  test('policy reflects saved battery and quiet-hour rules', () {
    final lowBattery = policyFor(scenarioById('walking'), batteryThreshold: 10);
    expect(lowBattery[1].next, 'Grouped');

    final quietHours = policyFor(
      scenarioById('stationary'),
      quietHoursActive: true,
    );
    expect(quietHours[0].next, 'Reduced');
    expect(quietHours[1].next, 'Batched');
  });

  test('activity classification uses movement signals', () {
    expect(
      classifyActivity(
        motionSensorAvailable: true,
        speedMps: 0,
        motionMagnitude: 9.8,
      ),
      'stationary',
    );
    expect(
      classifyActivity(
        motionSensorAvailable: true,
        speedMps: 5,
        motionMagnitude: 2,
      ),
      'driving',
    );
  });

  test('running and focus classification use distinct explicit signals', () {
    expect(
      classifyActivity(
        motionSensorAvailable: true,
        speedMps: 2.4,
        motionMagnitude: 20,
      ),
      'running',
    );
    expect(
      classifyActivity(
        motionSensorAvailable: true,
        speedMps: 0,
        motionMagnitude: 10,
        focusMode: true,
        now: DateTime(2026, 1, 1, 23),
      ),
      'night_focus',
    );
    expect(policyFor(scenarioById('night_focus')).first.next, 'Reduced');
  });

  test('activity changes require three consistent samples', () {
    final classifier = ActivityClassifier();
    expect(
      classifier.update(
        motionSensorAvailable: true,
        speedMps: 0,
        motionMagnitude: 10,
      ),
      'stationary',
    );
    for (var sample = 0; sample < 2; sample++) {
      expect(
        classifier.update(
          motionSensorAvailable: true,
          speedMps: 2.5,
          motionMagnitude: 22,
        ),
        'stationary',
      );
    }
    expect(
      classifier.update(
        motionSensorAvailable: true,
        speedMps: 2.5,
        motionMagnitude: 22,
      ),
      'running',
    );
  });

  test(
    'simulation inputs produce a policy delta without inferring the device',
    () {
      final simulated = scenarioFromSignals(
        base: scenarioById('stationary'),
        battery: 12,
        noiseDb: 85,
        speedMps: 2.5,
        motionMagnitude: 22,
        noiseThreshold: 70,
      );
      expect(simulated.activity, 'Running');
      expect(simulated.environment, 'Noisy');
      expect(simulated.battery, 12);

      final original = policyFor(scenarioById('stationary'));
      final changed = policyFor(simulated);
      final originalSampling = original
          .firstWhere((policy) => policy.name == 'Motion sampling')
          .next;
      final changedSampling = changed
          .firstWhere((policy) => policy.name == 'Motion sampling')
          .next;
      expect(originalSampling, '5 Hz requested');
      expect(changedSampling, '1 Hz requested');
    },
  );

  test('battery runtime comparison requires valid observed sessions', () {
    final baseline = BatteryEvaluationSession(
      mode: 'baseline',
      startedAt: DateTime(2026, 1, 1),
      startBatteryPercent: 80,
      platform: 'android',
    ).finish(endedAt: DateTime(2026, 1, 1, 1), endBatteryPercent: 78);
    final adaptive = BatteryEvaluationSession(
      mode: 'adaptive',
      startedAt: DateTime(2026, 1, 2),
      startBatteryPercent: 79,
      platform: 'android',
    ).finish(endedAt: DateTime(2026, 1, 2, 1), endBatteryPercent: 78);
    final comparison = compareBatteryRuntime(
      sessions: [baseline, adaptive],
      currentBatteryPercent: 50,
    );
    expect(comparison, isNotNull);
    expect(comparison!.baselineDischargePercentPerHour, 2);
    expect(comparison.adaptiveDischargePercentPerHour, 1);
    expect(comparison.estimatedMinutesGained, 1500);

    final shortSession = BatteryEvaluationSession(
      mode: 'baseline',
      startedAt: DateTime(2026, 1, 1),
      startBatteryPercent: 80,
      platform: 'android',
    ).finish(endedAt: DateTime(2026, 1, 1, 0, 20), endBatteryPercent: 79);
    expect(
      compareBatteryRuntime(
        sessions: [shortSession, adaptive],
        currentBatteryPercent: 50,
      ),
      isNull,
    );
  });

  test('motion sampling slows from 5 Hz to 1 Hz at the battery threshold', () {
    expect(
      motionSamplingPeriodForBattery(batteryLevel: 24, batteryThreshold: 25),
      const Duration(seconds: 1),
    );
    expect(
      motionSamplingPeriodForBattery(batteryLevel: 26, batteryThreshold: 25),
      const Duration(milliseconds: 200),
    );
  });

  test('low battery dims the app and disables optional power use', () {
    final response = batteryResponseFor(
      batteryLevel: 25,
      batteryThreshold: 25,
      ambientLightLux: 20,
      lightSensorAvailable: true,
    );

    expect(response.lowBattery, isTrue);
    expect(response.brightnessTarget, closeTo(0.22, 0.001));
    expect(response.allowAutomaticFlashlight, isFalse);
    expect(response.allowNoiseVolumeBoost, isFalse);

    final withoutLightSensor = batteryResponseFor(
      batteryLevel: 10,
      batteryThreshold: 25,
      ambientLightLux: 0,
      lightSensorAvailable: false,
    );
    expect(withoutLightSensor.brightnessTarget, closeTo(0.38, 0.001));

    final recovered = batteryResponseFor(
      batteryLevel: 26,
      batteryThreshold: 25,
      ambientLightLux: 20,
      lightSensorAvailable: true,
    );
    expect(recovered.lowBattery, isFalse);
    expect(recovered.allowAutomaticFlashlight, isTrue);
    expect(recovered.allowNoiseVolumeBoost, isTrue);
  });

  test('custom scenarios can be persisted and restored', () {
    const scenario = Scenario(
      'custom_test',
      'My test',
      'Walking',
      'Noisy',
      42,
      'Wi-Fi',
      'High',
      90,
      'Saved test scenario.',
    );

    final restored = Scenario.fromJson(scenario.toJson());
    expect(restored.id, scenario.id);
    expect(restored.battery, scenario.battery);
    expect(restored.environment, scenario.environment);
  });

  test('microphone calibration offset survives settings persistence', () {
    final settings = UserSettings()..noiseCalibrationOffset = 123.5;
    final restored = UserSettings()..updateFromJson(settings.toJson());
    expect(restored.noiseCalibrationOffset, 123.5);
  });

  test('priority app selections survive settings persistence', () {
    final settings = UserSettings()
      ..priorityAppPackages = ['com.example.mail']
      ..priorityVolumeTarget = 92;
    final restored = UserSettings()..updateFromJson(settings.toJson());
    expect(restored.priorityAppPackages, ['com.example.mail']);
    expect(restored.priorityVolumeTarget, 92);
  });

  test('legacy contact data is discarded from persisted settings', () {
    final settings = UserSettings()
      ..updateFromJson({
        'priorityContactNames': ['Alex Example'],
        'emergencyContactId': 'contact-2',
        'emergencyContactName': 'Alex',
        'emergencyPhoneNumber': '+15551234567',
      });
    final savedSettings = settings.toJson();
    expect(savedSettings.containsKey('priorityContactNames'), isFalse);
    expect(savedSettings.containsKey('emergencyContactId'), isFalse);
    expect(savedSettings.containsKey('emergencyContactName'), isFalse);
    expect(savedSettings.containsKey('emergencyPhoneNumber'), isFalse);
  });

  test('automatic flashlight preference survives settings persistence', () {
    final settings = UserSettings()..automaticFlashlightEnabled = true;
    final restored = UserSettings()..updateFromJson(settings.toJson());
    expect(restored.automaticFlashlightEnabled, isTrue);
  });

  testWidgets('Adaptix loads the overview', (WidgetTester tester) async {
    await tester.pumpWidget(const ContextOs());
    expect(find.text('Adaptix'), findsWidgets);
    expect(find.text('Context overview'), findsOneWidget);
  });

  testWidgets('first launch walkthrough explains the core features', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const ContextOs());
    await tester.pumpAndSettle();

    final sections = [
      'Overview',
      'Sensor monitor',
      'Classification',
      'Policy engine',
      'Adaptive behavior',
      'Resource monitor',
      'Scenario lab',
      'Event timeline',
      'Analytics',
      'Settings & data',
    ];
    expect(find.text(sections.first), findsOneWidget);
    for (final section in sections.skip(1)) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text(section), findsWidgets);
    }
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('adaptix.walkthroughComplete'), isTrue);
  });

  testWidgets('overview dashboard exposes live controls and section help', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ContextOs());
    expect(find.text('LIVE ANALYSIS'), findsOneWidget);
    expect(find.text('Start live analysis'), findsOneWidget);
    await tester.tap(find.byTooltip('Help with this section'));
    await tester.pumpAndSettle();
    expect(find.text('Context overview'), findsWidgets);
    expect(find.textContaining('live dashboard'), findsOneWidget);
  });

  testWidgets('More opens the preferences and privacy controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ContextOs());
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    expect(find.text('Settings & data'), findsOneWidget);
    expect(find.text('CUSTOM RULES'), findsOneWidget);
    expect(find.text('Privacy & local data'), findsOneWidget);
  });

  testWidgets('sensor monitor cards fit narrow screens', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ContextOs());
    expect(tester.takeException(), isNull, reason: 'overview layout');
    await tester.tap(find.text('Sensors'));
    await tester.pumpAndSettle();

    expect(find.text('LIVE WATCH SENSORS'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('battery evaluation analytics fits narrow screens', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AnalyticsView(
              samples: const [],
              evaluationSessions: const [],
              activeEvaluation: null,
              runtimeComparison: null,
              liveMode: false,
              liveBattery: 0,
              onExport: () {},
              onStartEvaluation: (_) {},
              onStopEvaluation: () {},
            ),
          ),
        ),
      ),
    );
    expect(
      find.text('Baseline vs. adaptive battery evaluation'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('scenario lab updates policy deltas from slider inputs', (
    WidgetTester tester,
  ) async {
    Scenario? recorded;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SimulationView(
              scenario: scenarioById('stationary'),
              selectedId: 'stationary',
              scenarios: scenarios,
              feedback: '',
              noiseThreshold: 70,
              batteryThreshold: 25,
              onSelected: (_) {},
              onSimulate: (scenario) => recorded = scenario,
              onAddScenario: (_) {},
              liveMode: true,
            ),
          ),
        ),
      ),
    );

    final batterySlider = tester.widget<Slider>(find.byType(Slider).first);
    batterySlider.onChanged!(12);
    await tester.pump();

    expect(find.text('Before: 5 Hz requested'), findsOneWidget);
    expect(find.text('After: 1 Hz requested'), findsOneWidget);
    await tester.ensureVisible(find.text('Record simulation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record simulation'));
    expect(recorded?.battery, 12);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adaptive and measured-resource screens fit narrow screens', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Adaptive(
              scenario: scenarioById('walking'),
              liveMode: true,
              quietHoursActive: false,
              batteryThreshold: 25,
              noiseThreshold: 70,
              noisyVolumeTarget: 70,
              hapticsEnabled: true,
              automaticFlashlightEnabled: false,
              flashlightActive: false,
              baselineEvaluation: false,
              motionSensorAvailable: true,
              lightSensorAvailable: true,
              adaptiveVolume: 70,
              adaptiveBrightness: 0.6,
              motionSamplingPeriod: const Duration(milliseconds: 200),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Resources(
              scenario: scenarioById('walking'),
              samples: [
                AnalyticsSample(
                  timestamp: DateTime(2026, 1, 1),
                  context: 'walking',
                  battery: 80,
                  network: 'Wi-Fi',
                  motion: 10,
                  noise: 40,
                  light: 100,
                ),
                AnalyticsSample(
                  timestamp: DateTime(2026, 1, 1, 0, 1),
                  context: 'stationary',
                  battery: 79,
                  network: 'Wi-Fi',
                  motion: 9,
                  noise: 35,
                  light: 120,
                ),
              ],
              liveMode: true,
              motionSampleCount: 20,
              motionSamplingPeriod: const Duration(seconds: 1),
              motionSessionDuration: const Duration(minutes: 1),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('80% fewer requested samples'), findsOneWidget);
    expect(find.text('80% → 79%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
