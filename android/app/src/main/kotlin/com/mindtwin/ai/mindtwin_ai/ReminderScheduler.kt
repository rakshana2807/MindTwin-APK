package com.mindtwin.ai.mindtwin_ai

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import org.json.JSONObject
import java.util.Calendar

object ReminderScheduler {
    private const val PREFS_NAME = "mindtwin_alarm_prefs"
    private const val KEY_REMINDERS = "scheduled_reminders_json"

    fun scheduleDailyReminder(
        context: Context,
        id: Int,
        title: String,
        body: String,
        hour: Int,
        minute: Int
    ) {
        ReminderBroadcastReceiver.ensureNotificationChannel(context)
        saveReminderRecord(context, id, title, body, hour, minute)
        scheduleAlarmInternal(context, id, title, body, hour, minute)
    }

    fun cancelReminder(context: Context, id: Int) {
        removeReminderRecord(context, id)
        val pendingIntent = buildPendingIntent(context, id, "", "")
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(pendingIntent)
        NotificationManagerCompat.from(context).cancel(id)
    }

    fun cancelAllReminders(context: Context, knownIds: List<Int>) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_REMINDERS)
            .apply()
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (id in knownIds) {
            alarmManager.cancel(buildPendingIntent(context, id, "", ""))
            NotificationManagerCompat.from(context).cancel(id)
        }
        NotificationManagerCompat.from(context).cancelAll()
    }

    fun showImmediate(context: Context, id: Int, title: String, body: String): Boolean {
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            return false
        }
        val intent = Intent(context, ReminderBroadcastReceiver::class.java).apply {
            putExtra(ReminderBroadcastReceiver.EXTRA_ID, id)
            putExtra(ReminderBroadcastReceiver.EXTRA_TITLE, title)
            putExtra(ReminderBroadcastReceiver.EXTRA_BODY, body)
        }
        ReminderBroadcastReceiver().onReceive(context, intent)
        return true
    }

    fun rescheduleAllFromStorage(context: Context) {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_REMINDERS, null) ?: return
        try {
            val json = JSONObject(raw)
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                val item = json.optJSONObject(key) ?: continue
                scheduleAlarmInternal(
                    context = context,
                    id = item.optInt("id", key.toIntOrNull() ?: continue),
                    title = item.optString("title", "MindTwin AI Check-in"),
                    body = item.optString("body", "Time for a mindful check-in."),
                    hour = item.optInt("hour", 9),
                    minute = item.optInt("minute", 0)
                )
            }
        } catch (_: Exception) {
            // Ignore malformed stored JSON
        }
    }

    private fun scheduleAlarmInternal(
        context: Context,
        id: Int,
        title: String,
        body: String,
        hour: Int,
        minute: Int
    ) {
        val calendar = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour.coerceIn(0, 23))
            set(Calendar.MINUTE, minute.coerceIn(0, 59))
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) {
                add(Calendar.DAY_OF_YEAR, 1)
            }
        }

        val pendingIntent = buildPendingIntent(context, id, title, body)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.setInexactRepeating(
            AlarmManager.RTC_WAKEUP,
            calendar.timeInMillis,
            AlarmManager.INTERVAL_DAY,
            pendingIntent
        )
    }

    private fun buildPendingIntent(
        context: Context,
        id: Int,
        title: String,
        body: String
    ): PendingIntent {
        val intent = Intent(context, ReminderBroadcastReceiver::class.java).apply {
            putExtra(ReminderBroadcastReceiver.EXTRA_ID, id)
            putExtra(ReminderBroadcastReceiver.EXTRA_TITLE, title)
            putExtra(ReminderBroadcastReceiver.EXTRA_BODY, body)
        }
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getBroadcast(
            context,
            id,
            intent,
            pendingFlags
        )
    }

    private fun saveReminderRecord(
        context: Context,
        id: Int,
        title: String,
        body: String,
        hour: Int,
        minute: Int
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_REMINDERS, "{}") ?: "{}"
        val root = try {
            JSONObject(raw)
        } catch (_: Exception) {
            JSONObject()
        }
        val item = JSONObject().apply {
            put("id", id)
            put("title", title)
            put("body", body)
            put("hour", hour)
            put("minute", minute)
        }
        root.put(id.toString(), item)
        prefs.edit().putString(KEY_REMINDERS, root.toString()).apply()
    }

    private fun removeReminderRecord(context: Context, id: Int) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_REMINDERS, null) ?: return
        try {
            val root = JSONObject(raw)
            root.remove(id.toString())
            prefs.edit().putString(KEY_REMINDERS, root.toString()).apply()
        } catch (_: Exception) {
            // Ignore malformed JSON
        }
    }
}
