package com.example.contextos_flutter

import android.content.Context
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraAccessException
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.os.Build
import android.content.Intent
import android.net.Uri
import android.provider.ContactsContract
import android.provider.Settings
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity(), SensorEventListener {
    companion object {
        private const val CHANNEL = "contextos/sensors"
        private const val PRIORITY_CHANNEL = "contextos/priority"
        private const val EMERGENCY_CALL_CHANNEL = "contextos/emergency_call"
        private const val PRIORITY_PREFERENCES = "contextos_priority"
        private const val PRIORITY_LISTENER_CLASS =
            "com.example.contextos_flutter.PriorityNotificationListener"
    }

    private val sensorManager by lazy { getSystemService(Context.SENSOR_SERVICE) as SensorManager }
    private val cameraManager by lazy { getSystemService(Context.CAMERA_SERVICE) as CameraManager }
    private val audioManager by lazy { getSystemService(Context.AUDIO_SERVICE) as AudioManager }
    private var lightLevel = 0.0
    private var hasLightReading = false
    private var flashlightCameraId: String? = null
    private var originalMusicVolume: Int? = null
    private var originalNotificationVolume: Int? = null
    private var watchBleController: WatchBleController? = null
    private var pendingContactPick: MethodChannel.Result? = null
    private val contactPicker = registerForActivityResult(
        ActivityResultContracts.StartActivityForResult(),
    ) { result ->
        completeContactPick(result.resultCode, result.data)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        watchBleController = WatchBleController(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSensorSnapshot" -> result.success(
                    mapOf(
                        "lightLux" to lightLevel,
                        "hasLightSensor" to
                            (sensorManager.getDefaultSensor(Sensor.TYPE_LIGHT) != null),
                        "hasLightReading" to hasLightReading,
                        "brightness" to getAppBrightness(),
                        "volumePercent" to getVolumePercent(),
                    ),
                )
                "startLiveAnalysisService" -> {
                    val microphone = call.argument<Boolean>("microphone") ?: false
                    val location = call.argument<Boolean>("location") ?: false
                    if (!microphone && !location) {
                        result.error(
                            "BACKGROUND_PERMISSION_REQUIRED",
                            "Microphone or location access is required for background analysis.",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    try {
                        LiveAnalysisForegroundService.start(
                            this,
                            microphone = microphone,
                            location = location,
                        )
                        result.success(true)
                    } catch (error: SecurityException) {
                        result.error(
                            "BACKGROUND_SERVICE_PERMISSION",
                            error.localizedMessage,
                            null,
                        )
                    } catch (error: IllegalStateException) {
                        result.error(
                            "BACKGROUND_SERVICE_START_FAILED",
                            error.localizedMessage,
                            null,
                        )
                    }
                }
                "stopLiveAnalysisService" -> {
                    LiveAnalysisForegroundService.stop(this)
                    result.success(true)
                }
                "hasFlashlight" -> try {
                    result.success(
                        cameraManager.cameraIdList.any { id ->
                            cameraManager.getCameraCharacteristics(id)
                                .get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
                        },
                    )
                } catch (error: CameraAccessException) {
                    result.error(
                        "FLASHLIGHT_CHECK_FAILED",
                        error.localizedMessage,
                        null,
                    )
                } catch (error: SecurityException) {
                    result.error(
                        "CAMERA_PERMISSION_REQUIRED",
                        error.localizedMessage,
                        null,
                    )
                }
                "setFlashlight" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    try {
                        if (enabled) {
                            val cameraId = cameraManager.cameraIdList.firstOrNull { id ->
                                cameraManager.getCameraCharacteristics(id)
                                    .get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
                            }
                            if (cameraId == null) {
                                result.error(
                                    "FLASHLIGHT_UNAVAILABLE",
                                    "This device has no available camera flash.",
                                    null,
                                )
                                return@setMethodCallHandler
                            }
                            cameraManager.setTorchMode(cameraId, true)
                            flashlightCameraId = cameraId
                        } else {
                            flashlightCameraId?.let {
                                cameraManager.setTorchMode(it, false)
                            }
                            flashlightCameraId = null
                        }
                        result.success(true)
                    } catch (error: CameraAccessException) {
                        result.error(
                            "FLASHLIGHT_CONTROL_FAILED",
                            error.localizedMessage,
                            null,
                        )
                    } catch (error: SecurityException) {
                        result.error(
                            "CAMERA_PERMISSION_REQUIRED",
                            error.localizedMessage,
                            null,
                        )
                    }
                }
                "setBrightness" -> {
                    val value = (call.argument<Number>("value")?.toDouble() ?: 0.5)
                        .coerceIn(0.05, 1.0)
                    runOnUiThread {
                        val attributes = window.attributes
                        attributes.screenBrightness = value.toFloat()
                        window.attributes = attributes
                    }
                    result.success(true)
                }
                "setVolume" -> {
                    val value = (call.argument<Number>("value")?.toInt() ?: 50)
                        .coerceIn(0, 80)
                    if (originalMusicVolume == null) {
                        originalMusicVolume =
                            audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                        originalNotificationVolume =
                            audioManager.getStreamVolume(AudioManager.STREAM_NOTIFICATION)
                    }
                    setStreamVolumePercent(AudioManager.STREAM_MUSIC, value)
                    setStreamVolumePercent(AudioManager.STREAM_NOTIFICATION, value)
                    result.success(getVolumePercent())
                }
                "restoreVolumes" -> {
                    result.success(restoreVolumes())
                }
                "openPrioritySettings" -> {
                    val action = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        Settings.ACTION_ZEN_MODE_PRIORITY_SETTINGS
                    } else {
                        Settings.ACTION_SOUND_SETTINGS
                    }
                    try {
                        startActivity(Intent(action))
                    } catch (error: ActivityNotFoundException) {
                        result.error(
                            "PRIORITY_SETTINGS_UNAVAILABLE",
                            error.localizedMessage,
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    result.success(true)
                }
                "resetSystemAdaptation" -> {
                    runOnUiThread {
                        val attributes = window.attributes
                        attributes.screenBrightness = -1f
                        window.attributes = attributes
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PRIORITY_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickContact" -> pickContact(result)
                "listApps" -> result.success(listApps())
                "isDemoBuild" -> result.success(isDemoBuild())
                "notificationAccessEnabled" ->
                    result.success(!isDemoBuild() && isNotificationAccessEnabled())
                "openNotificationAccessSettings" -> {
                    if (isDemoBuild()) {
                        result.error(
                            "DEMO_FEATURE_UNAVAILABLE",
                            "Notification-based alert prioritization is unavailable in the demo build.",
                            null,
                        )
                        return@setMethodCallHandler
                    }
                    try {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(true)
                    } catch (error: ActivityNotFoundException) {
                        result.error(
                            "NOTIFICATION_SETTINGS_UNAVAILABLE",
                            error.localizedMessage,
                            null,
                        )
                    }
                }
                "syncPrioritySelections" -> {
                    val contactNames = call.argument<List<String>>("contactNames").orEmpty()
                    val appPackages = call.argument<List<String>>("appPackages").orEmpty()
                    val target = (call.argument<Number>("targetVolume")?.toInt() ?: 85)
                        .coerceIn(50, 100)
                    getSharedPreferences(
                        PRIORITY_PREFERENCES,
                        Context.MODE_PRIVATE,
                    ).edit()
                        .putStringSet("contactNames", contactNames.toSet())
                        .putStringSet("appPackages", appPackages.toSet())
                        .putInt("targetVolume", target)
                        .apply()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EMERGENCY_CALL_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openDialer" -> {
                    val phoneNumber = call.argument<String>("phoneNumber")?.trim()
                    if (phoneNumber.isNullOrEmpty()) {
                        result.error("INVALID_PHONE_NUMBER", "A phone number is required.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        startActivity(
                            Intent(
                                Intent.ACTION_DIAL,
                                Uri.fromParts("tel", phoneNumber, null),
                            ),
                        )
                        result.success(true)
                    } catch (error: ActivityNotFoundException) {
                        result.error("DIALER_UNAVAILABLE", error.localizedMessage, null)
                    } catch (error: SecurityException) {
                        result.error("DIALER_UNAVAILABLE", error.localizedMessage, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun completeContactPick(resultCode: Int, data: Intent?) {
        val pending = pendingContactPick ?: return
        pendingContactPick = null
        if (resultCode != RESULT_OK || data?.data == null) {
            pending.success(null)
            return
        }

        val uri = data.data ?: run {
            pending.success(null)
            return
        }
        try {
            contentResolver.query(
                uri,
                arrayOf(
                    ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
                    ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    ContactsContract.CommonDataKinds.Phone.NUMBER,
                ),
                null,
                null,
                null,
            )?.use { cursor ->
                if (!cursor.moveToFirst()) {
                    pending.success(null)
                    return
                }
                val id = cursor.getString(
                    cursor.getColumnIndexOrThrow(
                        ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
                    ),
                ).orEmpty()
                val name = cursor.getString(
                    cursor.getColumnIndexOrThrow(
                        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    ),
                )?.trim().orEmpty()
                val number = cursor.getString(
                    cursor.getColumnIndexOrThrow(
                        ContactsContract.CommonDataKinds.Phone.NUMBER,
                    ),
                )?.trim().orEmpty()
                pending.success(
                    mapOf("id" to id, "name" to name, "phoneNumber" to number),
                )
            } ?: pending.success(null)
        } catch (error: SecurityException) {
            pending.error("CONTACT_PICK_FAILED", error.localizedMessage, null)
        }
    }

    override fun onResume() {
        super.onResume()
        sensorManager.getDefaultSensor(Sensor.TYPE_LIGHT)?.let {
            sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
        }
    }

    override fun onPause() {
        if (!LiveAnalysisForegroundService.isActive) {
            sensorManager.unregisterListener(this)
            hasLightReading = false
        }
        try {
            flashlightCameraId?.let { cameraManager.setTorchMode(it, false) }
            flashlightCameraId = null
        } catch (_: CameraAccessException) {
            flashlightCameraId = null
        } catch (_: SecurityException) {
            flashlightCameraId = null
        }
        if (!LiveAnalysisForegroundService.isActive) {
            restoreVolumes()
        }
        runOnUiThread {
            val attributes = window.attributes
            attributes.screenBrightness = -1f
            window.attributes = attributes
        }
        super.onPause()
    }

    override fun onDestroy() {
        watchBleController?.dispose()
        watchBleController = null
        super.onDestroy()
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type == Sensor.TYPE_LIGHT) {
            lightLevel = event.values.firstOrNull()?.toDouble() ?: lightLevel
            hasLightReading = true
        }
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit

    private fun getAppBrightness(): Double =
        window.attributes.screenBrightness
            .takeIf { it >= 0f }
            ?.toDouble()
            ?: (-1.0)

    private fun getVolumePercent(): Int {
        val stream = AudioManager.STREAM_MUSIC
        val max = audioManager.getStreamMaxVolume(stream).coerceAtLeast(1)
        val current = audioManager.getStreamVolume(stream)
        return ((current.toDouble() / max.toDouble()) * 100.0).toInt()
    }

    private fun setStreamVolumePercent(stream: Int, percent: Int) {
        val max = audioManager.getStreamMaxVolume(stream).coerceAtLeast(1)
        val index = ((percent.coerceIn(0, 80) / 100.0) * max).toInt().coerceIn(0, max)
        audioManager.setStreamVolume(stream, index, 0)
    }

    private fun restoreVolumes(): Int {
        originalMusicVolume?.let {
            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, it, 0)
        }
        originalNotificationVolume?.let {
            audioManager.setStreamVolume(AudioManager.STREAM_NOTIFICATION, it, 0)
        }
        originalMusicVolume = null
        originalNotificationVolume = null
        return getVolumePercent()
    }

    private fun listApps(): List<Map<String, String>> {
        val launcherIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val results = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packageManager.queryIntentActivities(
                launcherIntent,
                PackageManager.ResolveInfoFlags.of(0L),
            )
        } else {
            @Suppress("DEPRECATION")
            packageManager.queryIntentActivities(launcherIntent, 0)
        }
        return results
            .asSequence()
            .map { it.activityInfo.applicationInfo }
            .filter { it.packageName != packageName }
            .distinctBy { it.packageName }
            .map {
                mapOf(
                    "packageName" to it.packageName,
                    "label" to packageManager.getApplicationLabel(it).toString(),
                )
            }
            .sortedBy { it["label"]?.lowercase() }
            .toList()
    }

    private fun isNotificationAccessEnabled(): Boolean {
        val expected = ComponentName(packageName, PRIORITY_LISTENER_CLASS).flattenToString()
        val enabled = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        return enabled.split(':').any { it.equals(expected, ignoreCase = true) }
    }

    @Suppress("DEPRECATION")
    private fun isDemoBuild(): Boolean {
        val applicationInfo =
            packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA)
        return applicationInfo.metaData
            ?.getBoolean("io.github.channabasav7.adaptix.DEMO_MODE", false)
            ?: false
    }

    private fun pickContact(result: MethodChannel.Result) {
        if (pendingContactPick != null) {
            result.error("CONTACT_PICK_IN_PROGRESS", "A contact picker is already open.", null)
            return
        }
        pendingContactPick = result
        try {
            contactPicker.launch(
                Intent(
                    Intent.ACTION_PICK,
                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                ),
            )
        } catch (error: ActivityNotFoundException) {
            pendingContactPick = null
            result.error("CONTACT_PICKER_UNAVAILABLE", error.localizedMessage, null)
        }
    }

}
