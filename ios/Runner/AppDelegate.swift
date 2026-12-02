import Flutter
import HealthKit
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let healthStore = HKHealthStore()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ContextOsHealth")
    let channel = FlutterMethodChannel(
      name: "contextos/health",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "readSnapshot" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.readHealthSnapshot(result: result)
    }
  }

  private func readHealthSnapshot(result: @escaping FlutterResult) {
    guard HKHealthStore.isHealthDataAvailable(),
          let heartRate = HKObjectType.quantityType(forIdentifier: .heartRate),
          let steps = HKObjectType.quantityType(forIdentifier: .stepCount),
          let activeEnergy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)
    else {
      result(FlutterError(
        code: "HEALTHKIT_UNAVAILABLE",
        message: "Apple Health is unavailable on this device.",
        details: nil
      ))
      return
    }

    healthStore.requestAuthorization(toShare: nil, read: [heartRate, steps, activeEnergy]) {
      [weak self] _, error in
      guard let self else { return }
      if let error {
        DispatchQueue.main.async {
          result(FlutterError(
            code: "HEALTHKIT_AUTHORIZATION",
            message: error.localizedDescription,
            details: nil
          ))
        }
        return
      }
      self.queryHealthData(
        heartRate: heartRate,
        steps: steps,
        activeEnergy: activeEnergy,
        result: result
      )
    }
  }

  private func queryHealthData(
    heartRate: HKQuantityType,
    steps: HKQuantityType,
    activeEnergy: HKQuantityType,
    result: @escaping FlutterResult
  ) {
    let now = Date()
    let today = Calendar.current.startOfDay(for: now)
    let todayPredicate = HKQuery.predicateForSamples(
      withStart: today,
      end: now,
      options: .strictStartDate
    )
    let recentPredicate = HKQuery.predicateForSamples(
      withStart: now.addingTimeInterval(-24 * 60 * 60),
      end: now,
      options: .strictStartDate
    )
    let group = DispatchGroup()
    let lock = NSLock()
    var values: [String: Any] = [
      "heartRate": NSNull(),
      "steps": NSNull(),
      "activeCalories": NSNull(),
    ]

    func store(_ key: String, _ value: Any?) {
      lock.lock()
      values[key] = value ?? NSNull()
      lock.unlock()
    }

    group.enter()
    let heartRateQuery = HKSampleQuery(
      sampleType: heartRate,
      predicate: recentPredicate,
      limit: 1,
      sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
    ) { _, samples, _ in
      let sample = samples?.first as? HKQuantitySample
      let unit = HKUnit.count().unitDivided(by: .minute())
      store("heartRate", sample?.quantity.doubleValue(for: unit))
      group.leave()
    }
    healthStore.execute(heartRateQuery)

    for (key, type, unit) in [
      ("steps", steps, HKUnit.count()),
      ("activeCalories", activeEnergy, HKUnit.kilocalorie()),
    ] {
      group.enter()
      let query = HKStatisticsQuery(
        quantityType: type,
        quantitySamplePredicate: todayPredicate,
        options: .cumulativeSum
      ) { _, statistics, _ in
        store(key, statistics?.sumQuantity()?.doubleValue(for: unit))
        group.leave()
      }
      healthStore.execute(query)
    }

    group.notify(queue: .main) {
      values["updatedAt"] = ISO8601DateFormatter().string(from: now)
      result(values)
    }
  }
}
