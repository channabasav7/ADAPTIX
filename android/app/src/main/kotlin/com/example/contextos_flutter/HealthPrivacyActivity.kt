package com.example.contextos_flutter

import android.app.Activity
import android.app.AlertDialog
import android.os.Bundle

class HealthPrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        AlertDialog.Builder(this)
            .setTitle("ContextOS health data")
            .setMessage(
                "ContextOS reads health samples only when you tap Connect / refresh. " +
                    "The app displays the samples on this device and does not store or upload them. " +
                    "You can change access in Health Connect settings.",
            )
            .setPositiveButton(android.R.string.ok) { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
    }
}
