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
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity(), SensorEventListener {
    companion object {
        private const val CHANNEL = "contextos/sensors"
        private const val PRIORITY_CHANNEL = "contextos/priority"
        private const val EMERGENCY_CALL_CHANNEL = "contextos/emergency_call"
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
                "listContacts" -> {
                    if (checkSelfPermission(android.Manifest.permission.READ_CONTACTS) !=
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.error("CONTACT_PERMISSION_REQUIRED", "Allow contacts access first.", null)
                        return@setMethodCallHandler
                    }
                    result.success(listContacts())
                }
                "listEmergencyContacts" -> {
                    if (checkSelfPermission(android.Manifest.permission.READ_CONTACTS) !=
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.error("CONTACT_PERMISSION_REQUIRED", "Allow contacts access first.", null)
                        return@setMethodCallHandler
                    }
                    result.success(listEmergencyContacts())
                }
                "listApps" -> result.success(listApps())
                "notificationAccessEnabled" ->
                    result.success(isNotificationAccessEnabled())
                "openNotificationAccessSettings" -> {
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
                    val contactIds = call.argument<List<String>>("contactIds").orEmpty()
                    val appPackages = call.argument<List<String>>("appPackages").orEmpty()
                    val target = (call.argument<Number>("targetVolume")?.toInt() ?: 85)
                        .coerceIn(50, 100)
                    getSharedPreferences(
                        PriorityNotificationListener.PREFERENCES,
                        Context.MODE_PRIVATE,
                    ).edit()
                        .putStringSet("contactIds", contactIds.toSet())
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
                "placeCall" -> {
                    val phoneNumber = call.argument<String>("phoneNumber")?.trim()
                    if (phoneNumber.isNullOrEmpty()) {
                        result.error("INVALID_PHONE_NUMBER", "A phone number is required.", null)
                        return@setMethodCallHandler
                    }
                    if (checkSelfPermission(android.Manifest.permission.CALL_PHONE) !=
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.error("CALL_PERMISSION_REQUIRED", "Allow phone permission to place the call.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        startActivity(
                            Intent(
                                Intent.ACTION_CALL,
                                Uri.fromParts("tel", phoneNumber, null),
                            ),
                        )
                        result.success(true)
                    } catch (error: ActivityNotFoundException) {
                        result.error("CALL_UNAVAILABLE", error.localizedMessage, null)
                    } catch (error: SecurityException) {
                        result.error("CALL_PERMISSION_REQUIRED", error.localizedMessage, null)
                    }
                }
                else -> result.notImplemented()
            }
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

    private fun listContacts(): List<Map<String, String>> {
        val contacts = mutableListOf<Map<String, String>>()
        val projection = arrayOf(
            ContactsContract.Contacts._ID,
            ContactsContract.Contacts.DISPLAY_NAME_PRIMARY,
        )
        contentResolver.query(
            ContactsContract.Contacts.CONTENT_URI,
            projection,
            "${ContactsContract.Contacts.HAS_PHONE_NUMBER} = ?",
            arrayOf("1"),
            "${ContactsContract.Contacts.DISPLAY_NAME_PRIMARY} COLLATE NOCASE ASC",
        )?.use { cursor ->
            val idColumn = cursor.getColumnIndexOrThrow(ContactsContract.Contacts._ID)
            val nameColumn =
                cursor.getColumnIndexOrThrow(ContactsContract.Contacts.DISPLAY_NAME_PRIMARY)
            while (cursor.moveToNext()) {
                val name = cursor.getString(nameColumn)?.trim().orEmpty()
                if (name.isNotEmpty()) {
                    contacts.add(
                        mapOf(
                            "id" to cursor.getString(idColumn),
                            "name" to name,
                        ),
                    )
                }
            }
        }
        return contacts
    }

    private fun listEmergencyContacts(): List<Map<String, String>> {
        val contacts = mutableListOf<Map<String, String>>()
        val seenIds = mutableSetOf<String>()
        val projection = arrayOf(
            ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER,
            ContactsContract.CommonDataKinds.Phone.IS_SUPER_PRIMARY,
            ContactsContract.CommonDataKinds.Phone.IS_PRIMARY,
        )
        val sortOrder =
            "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} COLLATE NOCASE ASC, " +
                "${ContactsContract.CommonDataKinds.Phone.IS_SUPER_PRIMARY} DESC, " +
                "${ContactsContract.CommonDataKinds.Phone.IS_PRIMARY} DESC"
        contentResolver.query(
            ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
            projection,
            null,
            null,
            sortOrder,
        )?.use { cursor ->
            val idColumn =
                cursor.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.CONTACT_ID)
            val nameColumn =
                cursor.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
            val numberColumn =
                cursor.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.NUMBER)
            while (cursor.moveToNext()) {
                val id = cursor.getString(idColumn)
                val name = cursor.getString(nameColumn)?.trim().orEmpty()
                val phoneNumber = cursor.getString(numberColumn)?.trim().orEmpty()
                if (id.isNotEmpty() && name.isNotEmpty() && phoneNumber.isNotEmpty() &&
                    seenIds.add(id)
                ) {
                    contacts.add(
                        mapOf(
                            "id" to id,
                            "name" to name,
                            "phoneNumber" to phoneNumber,
                        ),
                    )
                }
            }
        }
        return contacts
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
        val expected = ComponentName(this, PriorityNotificationListener::class.java)
            .flattenToString()
        val enabled = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        return enabled.split(':').any { it.equals(expected, ignoreCase = true) }
    }

}
