package com.example.contextos_flutter

import android.content.ComponentName
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

class PriorityNotificationListener : NotificationListenerService() {
    companion object {
        const val PREFERENCES = "contextos_priority"
        private const val RESTORE_DELAY_MS = 5000L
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
        if (sbn.packageName in selectedApps) {
            raiseStream(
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

}
