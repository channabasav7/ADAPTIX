# Adaptix

Adaptix is a contextual device-sensing and adaptive-policy app built with Flutter.

## Run

```sh
flutter pub get
flutter run
```

## Validate

```sh
flutter analyze
flutter test
```

## Android APK

Signed APK downloads will be published on [GitHub Releases](https://github.com/channabasav7/ADAPTIX/releases). To build your own signed release, create a private Android keystore and an `android/key.properties` file with `storePassword`, `keyPassword`, `keyAlias`, and `storeFile` entries, then run:

```sh
flutter build apk --release --flavor full
flutter build apk --release --flavor demo
```

Keep the keystore and `android/key.properties` private and backed up. They are excluded from Git; losing the keystore prevents updates from being signed as the same app.

The `full` release retains optional notification-listener alert prioritization. The separate reduced-permission `demo` release is labeled Adaptix Demo, uses a `.demo` application ID, and omits the notification listener; automatic priority volume changes for selected apps and callers are unavailable there. Both variants keep live sensing, watch/Health Connect, flashlight, contact selection, and emergency dialer features. Contact selection uses Android's system picker without broad contacts permission, and low-heart-rate events open the dialer for user confirmation instead of placing calls directly. The demo build reduces sensitive access but cannot guarantee a Play Protect decision.

Android permission audit: location is used for live GPS speed; microphone and foreground-service permissions support live noise/voice analysis in the background; notification posting is used for the ongoing live-analysis service; camera access controls the optional torch; Health Connect read permissions support the on-demand watch data screen; Bluetooth permissions support watch connections; audio-settings and vibration permissions support the existing adaptation controls. Network state supports connectivity classification. Broad contacts and direct-call permissions have been removed. Activity-recognition permission was unused and has also been removed. The full variant alone declares the notification-listener service; no accessibility service is declared.

## Firebase Hosting

Build and deploy the browser app and the APK download page to the configured Firebase project:

```sh
flutter build web --release --no-tree-shake-icons
firebase deploy --only hosting
```

The web app is served at `/`; the Android APK download page is at `/download`. Voice activity detection and device-specific sensor controls are not available in a browser.

## Live sensor adaptation

Start **Live analysis** from the Sensor monitor to enable real device inputs:

- Battery level, network state, GPS speed (mobile), and accelerometer readings classify context.
- Motion sampling is requested at 5 Hz normally and reduced to 1 Hz at or below the configured low-battery threshold. The live context classifier uses motion and speed independently of battery state; battery and network remain separate policy inputs.
- On Android, low battery also dims Adaptix's app window, turns off its optional automatic flashlight, and suppresses noise-triggered volume boosts. Brightness returns to ambient-light adaptation (or the system default without a light sensor) after the battery recovers. Notification batching and background-work changes are recommendations only; Android does not let Adaptix silence or defer other apps' notifications. Selected priority alerts remain separately configured.
- Android and iOS use on-device voice activity detection while live analysis is active; speech is not transcribed and audio is not saved. Windows continues to show a microphone-level estimate without voice classification.
- Ambient level is smoothed and can be offset against a reference sound meter. A phone microphone is not a calibrated sound-level meter, so the result remains approximate and is not certified dB(A).
- On Android, a noisy environment can raise media and notification stream volume within the configured limit. Original volumes and app brightness are restored when analysis stops or the app is backgrounded.
- iOS supports an in-app haptic cue but does not permit changing system volume. Windows reports system audio controls as unavailable rather than simulating a change.
- Ambient light-based app brightness adaptation is currently Android-only.
- Optional Android automatic flashlight control is available in **More → Settings & data**. While live analysis is active, it turns on at 1 lux or darker and turns off above 3 lux; it requires camera permission, a device flash, and an ambient-light sensor. The flashlight is turned off when live analysis stops or the app is backgrounded.
- Haptic feedback is a short cue, not a change to the phone's global ringer/vibration mode. Use **Test vibration** in Settings to check the device motor.
- The overview can read synced heart rate, today's steps, active energy, blood oxygen, and the latest sleep session from Android Health Connect on demand (read-only, not stored by Adaptix). Apple Health currently provides heart rate, steps, and active energy. Health Connect data requires Android API 28 or later; the app build minimum is API 26.
- The Sensor monitor can connect directly to Android watches that expose the standard Bluetooth Heart Rate or Pulse Oximeter service and display their live notifications. It does not use Fire-Boltt-specific protocols; watches that do not expose those standard services require an official vendor SDK/API. Connecting directly may interrupt the companion app's Bluetooth connection.
- On Android, choose an emergency contact in **More → Settings & data** to open the dialer after a connected watch reports 60 bpm or lower. The event triggers once per low-rate episode and rearms above 60 bpm; the Sensor monitor must remain open, and you must confirm the call in the dialer. This threshold is not a diagnosis or guarantee of an emergency.
- On Android, **Priority contacts and apps** lets you select contacts through Android's system picker and select installed apps. Adaptix receives details only for the selected contact; it does not request broad contacts permission. Enabling Android notification access is optional and lets the full build inspect posted notifications to match selected apps and incoming-call names; notification content is checked on-device and is not saved. A match can temporarily raise the global notification or ring volume for up to five seconds. Android does not expose per-app notification volume, and notification listeners may run after an alert starts, so this is best-effort. The demo build omits the listener, so this automatic alert prioritization is unavailable there.

Location and microphone access are requested only when live analysis starts. Permissions can be changed in the operating system's app settings. On Android, when notification permission and microphone or location access are granted, live analysis uses an ongoing foreground notification and continues while Adaptix is in the background; stop it from the Overview or Sensor monitor. Android can still stop a process after a force-stop, reboot, or under system resource pressure. If the required permissions are unavailable, analysis stops when the app backgrounds. On iOS, live analysis stops when the app backgrounds. Add the Adaptix widget from the launcher's widget gallery. Android and iOS home-screen widgets show the latest saved context and readings and open Adaptix for controls; the operating system may limit widget refresh frequency. iOS widget data requires the configured App Group entitlement for both the app and widget extension, registered with the Apple Developer team used to sign the app. Android Health Connect access is separately requested when you connect or refresh watch data; contact and notification access are optional priority features. The iOS minimum version is 15.1 for the bundled voice-detection runtime.

## Rules, history, and analytics

- Configure the low-battery and ambient-noise thresholds, Android volume target, and haptic cue in **More → Settings & data**.
- Correct a context from the Classification screen; corrections are remembered for similar live signal groups.
- Event history, custom scenarios, corrections, settings, and measured analytics are stored locally on the device. Use **Delete local data** to remove history, analytics, custom scenarios, corrections, and saved contacts/apps, including the emergency-call contact.
- Analytics contain actual samples collected during live analysis; no simulated trend line is shown. Export uses the platform share sheet to share CSV text.
- **Analytics → Baseline vs. adaptive battery evaluation** records battery level and elapsed time for separate runs. Start Live analysis, run a baseline session for at least 30 minutes until battery drops by at least 1 percentage point, then repeat in adaptive mode. Keep the same phone, start levels within 10 points, and the sessions within 14 days; avoid charging and keep conditions as similar as possible. Adaptix estimates remaining runtime from the two observed discharge rates. This is a coarse estimate from battery percentages, not a controlled benchmark or a guarantee of savings; short or incomparable sessions do not produce an estimate. Android and iOS are supported.
- The Resource screen reports observed accelerometer callbacks, requested sampling cadence, stored battery trend, and context transitions. These are measurements for local evaluation, not proof of CPU, network, or battery savings; compare repeated baseline and adaptive runs under similar conditions before making performance claims.
- Adaptix applies only controls exposed to the app (including motion sampling and supported Android brightness/audio/flashlight behavior). System-wide notification scheduling, background sync, CPU scheduling, and other apps' behavior remain policy recommendations.
- Scheduled quiet hours affect in-app notification policy while Adaptix is open. They do not change system Do Not Disturb.
- The Scenario Lab provides adjustable battery, noise, speed, and acceleration inputs plus an explicit focus-mode input. Its classifications and policy comparisons are simulated; recording a scenario does not change device state or live sensor readings and does not count as live analytics.
- New users get a guided walkthrough of all ten sections on first launch. Use the help icon at the top of any section for a focused explanation, or replay the guide from **More → Settings & data → Replay the field guide**.

