package com.mindtwin.ai.mindtwin_ai

import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val NOTIFICATION_CHANNEL = "com.mindtwin.ai/notifications"
    }

    private var frontCameraRecorderPlugin: FrontCameraRecorderPlugin? = null
    private var ambientAudioSynthPlugin: AmbientAudioSynthPlugin? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        frontCameraRecorderPlugin = FrontCameraRecorderPlugin(applicationContext).also {
            it.registerWith(flutterEngine)
        }
        ambientAudioSynthPlugin = AmbientAudioSynthPlugin().also {
            it.registerWith(flutterEngine)
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NOTIFICATION_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "initializeChannel" -> {
                    ReminderBroadcastReceiver.ensureNotificationChannel(this)
                    result.success(true)
                }
                "areSystemNotificationsEnabled" -> {
                    val enabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
                    result.success(enabled)
                }
                "scheduleDailyReminder" -> {
                    val id = call.argument<Int>("id") ?: 1001
                    val title = call.argument<String>("title") ?: "MindTwin AI Check-in"
                    val body = call.argument<String>("body") ?: "Take a mindful pause today."
                    val hour = call.argument<Int>("hour") ?: 9
                    val minute = call.argument<Int>("minute") ?: 0
                    ReminderScheduler.scheduleDailyReminder(this, id, title, body, hour, minute)
                    result.success(true)
                }
                "cancelReminder" -> {
                    val id = call.argument<Int>("id") ?: 1001
                    ReminderScheduler.cancelReminder(this, id)
                    result.success(true)
                }
                "cancelAllReminders" -> {
                    val ids = call.argument<List<Int>>("ids") ?: listOf(1001, 1002, 1003)
                    ReminderScheduler.cancelAllReminders(this, ids)
                    result.success(true)
                }
                "showNow" -> {
                    val id = call.argument<Int>("id") ?: 9001
                    val title = call.argument<String>("title") ?: "MindTwin AI Reminder"
                    val body = call.argument<String>("body") ?: "Your wellness reminders are active."
                    val posted = ReminderScheduler.showImmediate(this, id, title, body)
                    result.success(posted)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onPause() {
        ambientAudioSynthPlugin?.setPausedFromLifecycle(true)
        super.onPause()
    }

    override fun onDestroy() {
        frontCameraRecorderPlugin?.stopAndCloseCamera()
        ambientAudioSynthPlugin?.stopAmbient()
        super.onDestroy()
    }
}
