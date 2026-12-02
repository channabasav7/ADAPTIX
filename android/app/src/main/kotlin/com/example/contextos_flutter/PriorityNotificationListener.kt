package com.example.contextos_flutter

import android.app.Notification
import android.Manifest
import android.content.ComponentName
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.ContactsContract
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import java.util.Locale

class PriorityNotificationListener : NotificationListenerService() {
    companion object {
        const val PREFERENCES = "contextos_priority"
        private const val RESTORE_DELAY_MS = 5000L
        private const val TAG = "ContextOSPriority"
    }

    private data class VolumeChange(val original: Int, val applied: Int)

    private val audioManager by lazy { getSystemService(AUDIO_SERVICE) as AudioManager }
    private val handler = Handler(Looper.getMainLooper())
    private val volumeChanges = mutableMapOf<Int, VolumeChange>()
    private val restoreVolumes = Runnable {
        synchronized(volumeChanges) {
            volumeChanges.forEach { (stream, change) ->
                if (audioManager.getStreamVolume(stream) == change.applied) {
                    audioManager.setStreamVolume(stream, change.original, 0)
                }
            }
            volumeChanges.clear()
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val preferences = getSharedPreferences(PREFERENCES, MODE_PRIVATE)
        val selectedApps = preferences.getStringSet("appPackages", emptySet()).orEmpty()
        val isSelectedApp = sbn.packageName in selectedApps
        val selectedNames = if (sbn.notification.category == Notification.CATEGORY_CALL) {
            selectedContactNames()
        } else {
            emptySet()
        }
        val isSelectedContact = sbn.notification.category == Notification.CATEGORY_CALL &&
            notificationText(sbn.notification).any { text ->
                selectedNames.any { name ->
                    name.length >= 3 && text.contains(name, ignoreCase = true)
                }
            }

        when {
            isSelectedContact -> raiseStream(
                AudioManager.STREAM_RING,
                preferences.getInt("targetVolume", 85),
            )
            isSelectedApp -> raiseStream(
                AudioManager.STREAM_NOTIFICATION,
                preferences.getInt("targetVolume", 85),
            )
        }
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        requestRebind(ComponentName(this, PriorityNotificationListener::class.java))
    }

    override fun onDestroy() {
        handler.removeCallbacks(restoreVolumes)
        restoreVolumes.run()
        super.onDestroy()
    }

    private fun raiseStream(stream: Int, targetPercent: Int) {
        val maximum = audioManager.getStreamMaxVolume(stream).coerceAtLeast(1)
        val targetIndex = (maximum * targetPercent.coerceIn(50, 100) / 100.0)
            .toInt()
            .coerceIn(0, maximum)
        val current = audioManager.getStreamVolume(stream)
        if (current >= targetIndex) return

        synchronized(volumeChanges) {
            val original = volumeChanges[stream]?.original ?: current
            audioManager.setStreamVolume(stream, targetIndex, 0)
            volumeChanges[stream] = VolumeChange(original, targetIndex)
            handler.removeCallbacks(restoreVolumes)
            handler.postDelayed(restoreVolumes, RESTORE_DELAY_MS)
        }
    }

    private fun selectedContactNames(): Set<String> {
        if (checkSelfPermission(Manifest.permission.READ_CONTACTS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            Log.w(TAG, "Contacts permission is not granted; skipping contact matching.")
            return emptySet()
        }
        val ids = getSharedPreferences(PREFERENCES, MODE_PRIVATE)
            .getStringSet("contactIds", emptySet())
            .orEmpty()
            .filter(String::isNotBlank)
        if (ids.isEmpty()) return emptySet()

        val names = mutableSetOf<String>()
        val placeholders = ids.joinToString(",") { "?" }
        try {
            contentResolver.query(
                ContactsContract.Contacts.CONTENT_URI,
                arrayOf(ContactsContract.Contacts.DISPLAY_NAME_PRIMARY),
                "${ContactsContract.Contacts._ID} IN ($placeholders)",
                ids.toTypedArray(),
                null,
            )?.use { cursor ->
                val nameColumn =
                    cursor.getColumnIndexOrThrow(ContactsContract.Contacts.DISPLAY_NAME_PRIMARY)
                while (cursor.moveToNext()) {
                    cursor.getString(nameColumn)
                        ?.trim()
                        ?.takeIf(String::isNotEmpty)
                        ?.let { names.add(it.lowercase(Locale.ROOT)) }
                }
            }
        } catch (_: SecurityException) {
            Log.w(TAG, "Contacts access was revoked; skipping contact matching.")
            return emptySet()
        }
        return names
    }

    private fun notificationText(notification: Notification): List<String> {
        val extras = notification.extras ?: return emptyList()
        val texts = mutableListOf<String>()
        listOf(
            Notification.EXTRA_TITLE,
            Notification.EXTRA_TEXT,
            Notification.EXTRA_BIG_TEXT,
            Notification.EXTRA_SUB_TEXT,
        ).forEach { key ->
            extras.getCharSequence(key)?.toString()?.let(texts::add)
        }
        extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
            ?.forEach { texts.add(it.toString()) }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            extras.getParcelableArrayList<android.app.Person>(Notification.EXTRA_PEOPLE_LIST)
                ?.mapNotNull { it.name?.toString() }
                ?.let(texts::addAll)
        }
        return texts.map { it.lowercase(Locale.ROOT) }
    }
}
