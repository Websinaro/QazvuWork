package com.qazvu.qazvuwork

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * The Flutter engine is held by [CallBridge], not by this screen, so a call
 * keeps running after the app is swiped out of recent apps.
 */
class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        CallBridge.activity = this
        super.onCreate(savedInstanceState)
        createNotificationChannels()
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val high = NotificationManager.IMPORTANCE_HIGH
        val calls = NotificationChannel("calls", "Incoming calls", high)
        calls.setSound(
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE),
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE).build()
        )
        calls.enableVibration(true)
        getSystemService(NotificationManager::class.java).createNotificationChannels(
            listOf(
                NotificationChannel("bookings", "Booking updates", high),
                NotificationChannel("messages", "Messages", high),
                calls
            )
        )
    }

    override fun onDestroy() {
        super.onDestroy()
        if (CallBridge.activity === this) CallBridge.activity = null
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        CallBridge.engine(context)

    override fun shouldDestroyEngineWithHost(): Boolean = !CallBridge.keepEngine

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        CallBridge.attach(applicationContext, flutterEngine)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (!CallBridge.keepEngine) CallBridge.forgetEngine(applicationContext)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
