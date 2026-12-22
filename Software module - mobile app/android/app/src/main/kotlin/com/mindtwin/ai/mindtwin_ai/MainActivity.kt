package com.mindtwin.ai.mindtwin_ai

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val NOTIFICATION_CHANNEL = "com.mindtwin.ai/notifications"
        private const val PDF_SAVER_CHANNEL = "com.mindtwin.ai/pdf_saver"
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

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PDF_SAVER_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "savePdfToDownloads") {
                val fileName = call.argument<String>("fileName")
                val bytes = call.argument<ByteArray>("bytes")
                if (fileName.isNullOrBlank() || bytes == null || bytes.isEmpty()) {
                    result.error("INVALID_ARGS", "Missing PDF fileName or bytes.", null)
                    return@setMethodCallHandler
                }
                try {
                    val savedPath = savePdfToDownloads(fileName, bytes)
                    result.success(savedPath)
                } catch (e: Exception) {
                    result.error("SAVE_FAILED", e.message ?: "Failed to save PDF.", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun savePdfToDownloads(fileName: String, bytes: ByteArray): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, "application/pdf")
                put(
                    MediaStore.Downloads.RELATIVE_PATH,
                    "${Environment.DIRECTORY_DOWNLOADS}/MindTwin AI"
                )
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = applicationContext.contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Could not create MediaStore download entry.")
            try {
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                    stream.flush()
                } ?: throw IllegalStateException("Could not open MediaStore output stream.")
                values.clear()
                values.put(MediaStore.Downloads.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
            return "Downloads/MindTwin AI/$fileName"
        }

        @Suppress("DEPRECATION")
        val downloadsDir = File(
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
            "MindTwin AI"
        )
        if (!downloadsDir.exists()) {
            downloadsDir.mkdirs()
        }
        val outFile = File(downloadsDir, fileName)
        outFile.writeBytes(bytes)
        return outFile.absolutePath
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
