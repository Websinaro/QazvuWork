package com.qazvu.qazvuwork

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qazvuwork/call")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        startCallService()
                        result.success(null)
                    }
                    "stop" -> {
                        stopCallService()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        stopCallService()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun startCallService() {
        try {
            // The app is on screen here, so a plain start is allowed.
            startService(Intent(this, CallAudioService::class.java))
        } catch (e: Exception) {
            // Already in the background; nothing to do.
        }
        // Android 13+: without this the call still runs, but its notification is hidden.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
        }
    }

    private fun stopCallService() {
        stopService(Intent(this, CallAudioService::class.java))
    }
}
