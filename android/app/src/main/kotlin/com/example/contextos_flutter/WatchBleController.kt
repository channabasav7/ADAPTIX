package com.example.contextos_flutter

import android.Manifest
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.BluetoothStatusCodes
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.ArrayDeque
import java.util.UUID

class WatchBleController(
    private val activity: FlutterFragmentActivity,
    messenger: BinaryMessenger,
) {
    companion object {
        private val HEART_RATE_SERVICE = UUID.fromString("0000180d-0000-1000-8000-00805f9b34fb")
        private val HEART_RATE_MEASUREMENT = UUID.fromString("00002a37-0000-1000-8000-00805f9b34fb")
        private val PULSE_OXIMETER_SERVICE = UUID.fromString("00001822-0000-1000-8000-00805f9b34fb")
        private val PULSE_OXIMETER_MEASUREMENT =
            UUID.fromString("00002a5f-0000-1000-8000-00805f9b34fb")
        private val CLIENT_CONFIGURATION =
            UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
    }

    private fun emitBondedDevices(devices: Set<BluetoothDevice>) {
        devices.forEach { device ->
            emit(
                mapOf(
                    "type" to "device",
                    "id" to device.address,
                    "name" to (device.name ?: "Paired Bluetooth device"),
                    "rssi" to 0,
                    "paired" to true,
                ),
            )
        }
    }

    private val bluetoothManager =
        activity.getSystemService(BluetoothManager::class.java)
    private val handler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var scanCallback: ScanCallback? = null
    private var currentGatt: BluetoothGatt? = null
    private var connectedName: String? = null
    private val pendingDescriptors = ArrayDeque<BluetoothGattDescriptor>()
    private var descriptorGatt: BluetoothGatt? = null

    private val scanTimeout = Runnable {
        stopScan()
        emit(mapOf("type" to "scanComplete"))
    }

    init {
        MethodChannel(messenger, "contextos/watch_ble").setMethodCallHandler { call, result ->
            when (call.method) {
                "startWatchScan" -> startScan(result)
                "connectWatch" -> connect(call.argument<String>("id"), result)
                "disconnectWatch" -> disconnect(result)
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "contextos/watch_ble_events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            },
        )
    }

    fun dispose() {
        stopScan()
        currentGatt?.let {
            try {
                it.disconnect()
            } catch (_: SecurityException) {
                // Permission may have been revoked while the activity was open.
            }
            it.close()
        }
        currentGatt = null
    }

    private fun startScan(result: MethodChannel.Result) {
        if (!hasBluetoothPermissions()) {
            result.error("BLUETOOTH_PERMISSION_REQUIRED", "Allow Nearby devices access first.", null)
            return
        }
        val adapter = bluetoothManager?.adapter
        if (adapter == null || !adapter.isEnabled) {
            result.error("BLUETOOTH_OFF", "Turn on Bluetooth to scan for the watch.", null)
            return
        }
        val scanner = adapter.bluetoothLeScanner
        if (scanner == null) {
            result.error("BLE_UNAVAILABLE", "Bluetooth LE scanning is unavailable on this phone.", null)
            return
        }

        stopScan()
        scanCallback = object : ScanCallback() {
            override fun onScanResult(callbackType: Int, result: ScanResult) {
                val device = result.device
                emit(
                    mapOf(
                        "type" to "device",
                        "id" to device.address,
                        "name" to (device.name ?: result.scanRecord?.deviceName ?: "Unknown device"),
                        "rssi" to result.rssi,
                        "paired" to (device.bondState == BluetoothDevice.BOND_BONDED),
                    ),
                )
            }

            override fun onScanFailed(errorCode: Int) {
                stopScan()
                emit(mapOf("type" to "error", "message" to "Bluetooth scan failed ($errorCode)."))
            }
        }
        try {
            scanner.startScan(
                null,
                ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(),
                scanCallback,
            )
            emitBondedDevices(adapter.bondedDevices)
            handler.postDelayed(scanTimeout, 12_000)
            result.success(null)
        } catch (error: SecurityException) {
            scanCallback = null
            result.error("BLUETOOTH_PERMISSION_REQUIRED", error.localizedMessage, null)
        } catch (error: IllegalStateException) {
            scanCallback = null
            result.error("BLE_SCAN_FAILED", error.localizedMessage, null)
        }
    }

    private fun connect(address: String?, result: MethodChannel.Result) {
        if (!hasBluetoothPermissions()) {
            result.error("BLUETOOTH_PERMISSION_REQUIRED", "Allow Nearby devices access first.", null)
            return
        }
        if (address.isNullOrBlank()) {
            result.error("INVALID_DEVICE", "The selected watch has no Bluetooth address.", null)
            return
        }
        val adapter = bluetoothManager?.adapter
        if (adapter == null || !adapter.isEnabled) {
            result.error("BLUETOOTH_OFF", "Turn on Bluetooth to connect to the watch.", null)
            return
        }

        stopScan()
        currentGatt?.close()
        currentGatt = null
        pendingDescriptors.clear()
        descriptorGatt = null

        try {
            val device = adapter.getRemoteDevice(address)
            connectedName = device.name
            currentGatt = device.connectGatt(
                activity,
                false,
                gattCallback,
                BluetoothDevice.TRANSPORT_LE,
            )
            if (currentGatt == null) {
                result.error("BLE_CONNECT_FAILED", "Android could not start the watch connection.", null)
            } else {
                result.success(null)
            }
        } catch (error: SecurityException) {
            result.error("BLUETOOTH_PERMISSION_REQUIRED", error.localizedMessage, null)
        } catch (error: IllegalArgumentException) {
            result.error("INVALID_DEVICE", error.localizedMessage, null)
        }
    }

    private fun disconnect(result: MethodChannel.Result) {
        stopScan()
        val gatt = currentGatt
        currentGatt = null
        pendingDescriptors.clear()
        descriptorGatt = null
        if (gatt == null) {
            result.success(null)
            return
        }
        try {
            gatt.disconnect()
            gatt.close()
            result.success(null)
        } catch (error: SecurityException) {
            gatt.close()
            result.error("BLUETOOTH_PERMISSION_REQUIRED", error.localizedMessage, null)
        }
    }

    private val gattCallback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            if (gatt != currentGatt) return
            if (status != BluetoothGatt.GATT_SUCCESS) {
                emit(mapOf("type" to "error", "message" to "Watch connection failed ($status)."))
                gatt.close()
                currentGatt = null
                return
            }
            when (newState) {
                BluetoothProfile.STATE_CONNECTED -> {
                    emit(mapOf("type" to "connected", "name" to (connectedName ?: "Watch")))
                    try {
                        if (!gatt.discoverServices()) {
                            emit(
                                mapOf(
                                    "type" to "error",
                                    "message" to "Could not request Bluetooth services from the watch.",
                                ),
                            )
                        }
                    } catch (error: SecurityException) {
                        emit(
                            mapOf(
                                "type" to "error",
                                "message" to (error.localizedMessage ?: "Bluetooth permission was revoked."),
                            ),
                        )
                    }
                }
                BluetoothProfile.STATE_DISCONNECTED -> {
                    emit(mapOf("type" to "disconnected"))
                    gatt.close()
                    currentGatt = null
                }
            }
        }

        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            if (gatt != currentGatt) return
            if (status != BluetoothGatt.GATT_SUCCESS) {
                emit(mapOf("type" to "error", "message" to "Watch service discovery failed ($status)."))
                return
            }

            val heartRate = gatt.getService(HEART_RATE_SERVICE)
                ?.getCharacteristic(HEART_RATE_MEASUREMENT)
            val oxygen = gatt.getService(PULSE_OXIMETER_SERVICE)
                ?.getCharacteristic(PULSE_OXIMETER_MEASUREMENT)
            val heartRateAvailable = enableNotifications(gatt, heartRate)
            val oxygenAvailable = enableNotifications(gatt, oxygen)
            emit(
                mapOf(
                    "type" to "services",
                    "heartRate" to heartRateAvailable,
                    "oxygen" to oxygenAvailable,
                ),
            )
        }

        override fun onDescriptorWrite(
            gatt: BluetoothGatt,
            descriptor: BluetoothGattDescriptor,
            status: Int,
        ) {
            if (gatt != descriptorGatt) return
            if (status != BluetoothGatt.GATT_SUCCESS) {
                emit(
                    mapOf(
                        "type" to "error",
                        "message" to "Could not enable a watch sensor notification ($status).",
                    ),
                )
            }
            if (pendingDescriptors.isNotEmpty()) pendingDescriptors.removeFirst()
            writeNextDescriptor(gatt)
        }

        @Suppress("DEPRECATION")
        override fun onCharacteristicChanged(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            publishReading(characteristic.uuid, characteristic.value ?: return)
        }

        override fun onCharacteristicChanged(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            publishReading(characteristic.uuid, value)
        }
    }

    private fun enableNotifications(
        gatt: BluetoothGatt,
        characteristic: BluetoothGattCharacteristic?,
    ): Boolean {
        if (characteristic == null) return false
        val properties = characteristic.properties
        val canNotify = properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY != 0
        val canIndicate = properties and BluetoothGattCharacteristic.PROPERTY_INDICATE != 0
        if (!canNotify && !canIndicate) return false

        val descriptor = characteristic.getDescriptor(CLIENT_CONFIGURATION)
        if (descriptor == null) {
            emit(
                mapOf(
                    "type" to "error",
                    "message" to "A standard sensor service is present, but its notification descriptor is missing.",
                ),
            )
            return false
        }
        if (!gatt.setCharacteristicNotification(characteristic, true)) {
            emit(mapOf("type" to "error", "message" to "Could not subscribe to a watch sensor."))
            return false
        }
        val value = if (canNotify) {
            BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
        } else {
            BluetoothGattDescriptor.ENABLE_INDICATION_VALUE
        }
        descriptorGatt = gatt
        pendingDescriptors.addLast(descriptor)
        if (pendingDescriptors.size == 1) writeNextDescriptor(gatt, value)
        return true
    }

    private fun writeNextDescriptor(
        gatt: BluetoothGatt,
        initialValue: ByteArray? = null,
    ) {
        if (pendingDescriptors.isEmpty() || gatt != descriptorGatt) return
        val descriptor = pendingDescriptors.first()
        val value = initialValue ?: if (
            descriptor.characteristic.properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY != 0
        ) {
            BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
        } else {
            BluetoothGattDescriptor.ENABLE_INDICATION_VALUE
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val result = gatt.writeDescriptor(descriptor, value)
                if (result != BluetoothStatusCodes.SUCCESS) {
                    emit(
                        mapOf(
                            "type" to "error",
                            "message" to "Could not enable a watch sensor notification ($result).",
                        ),
                    )
                    pendingDescriptors.removeFirst()
                    writeNextDescriptor(gatt)
                }
            } else {
                @Suppress("DEPRECATION")
                run {
                    descriptor.value = value
                    if (!gatt.writeDescriptor(descriptor)) {
                        emit(
                            mapOf(
                                "type" to "error",
                                "message" to "Could not enable a watch sensor notification.",
                            ),
                        )
                        pendingDescriptors.removeFirst()
                        writeNextDescriptor(gatt)
                    }
                }
            }
        } catch (error: SecurityException) {
            emit(
                mapOf(
                    "type" to "error",
                    "message" to (error.localizedMessage ?: "Bluetooth permission was revoked."),
                ),
            )
            pendingDescriptors.removeFirst()
            writeNextDescriptor(gatt)
        }
    }

    private fun publishReading(uuid: UUID, value: ByteArray) {
        val kind = when (uuid) {
            HEART_RATE_MEASUREMENT -> "heartRate"
            PULSE_OXIMETER_MEASUREMENT -> "oxygen"
            else -> return
        }
        emit(
            mapOf(
                "type" to "reading",
                "kind" to kind,
                "value" to value.map { it.toInt() and 0xff },
            ),
        )
    }

    private fun hasBluetoothPermissions(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return activity.checkSelfPermission(Manifest.permission.BLUETOOTH_SCAN) ==
                PackageManager.PERMISSION_GRANTED &&
                activity.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) ==
                PackageManager.PERMISSION_GRANTED
        }
        return activity.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun stopScan() {
        handler.removeCallbacks(scanTimeout)
        val callback = scanCallback ?: return
        scanCallback = null
        try {
            val scanner: BluetoothLeScanner? = bluetoothManager?.adapter?.bluetoothLeScanner
            scanner?.stopScan(callback)
        } catch (_: SecurityException) {
            // A permission change may race with scanner cleanup.
        }
    }

    private fun emit(event: Map<String, Any?>) {
        activity.runOnUiThread { eventSink?.success(event) }
    }
}
