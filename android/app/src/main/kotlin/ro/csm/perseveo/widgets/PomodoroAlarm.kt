package ro.csm.perseveo.widgets

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import ro.csm.perseveo.MainActivity
import ro.csm.perseveo.R

/**
 * The shared Pomodoro state in `HomeWidgetPreferences` (the file the app
 * reads through home_widget). The Pomodoro keys are the only ones native
 * code writes there (docs/WIDGETS.md › Pomodoro widget); the snapshots stay
 * read-only. The per-widget length lives in its own file.
 */
object PomodoroStore {
    private const val CONFIG_PREFS = "PomodoroWidget"
    private fun minutesKey(appWidgetId: Int) = "minutes_$appWidgetId"

    private fun shared(context: Context) =
        context.getSharedPreferences(WidgetContract.PREFERENCES_NAME, Context.MODE_PRIVATE)

    fun state(context: Context): PomodoroState? =
        PomodoroState.parse(shared(context).getString(PomodoroContract.STATE_KEY, null))

    /** Writes [state] (`null` = idle) and, when given, appends an analytics event in the same commit. */
    fun write(context: Context, state: PomodoroState?, event: ((String?) -> String)? = null) {
        val prefs = shared(context)
        val editor = prefs.edit()
        if (state == null) editor.remove(PomodoroContract.STATE_KEY)
        else editor.putString(PomodoroContract.STATE_KEY, state.toJson())
        if (event != null) {
            editor.putString(PomodoroContract.EVENTS_KEY, event(prefs.getString(PomodoroContract.EVENTS_KEY, null)))
        }
        editor.commit()
    }

    fun minutes(context: Context, appWidgetId: Int): Int {
        val prefs = context.getSharedPreferences(CONFIG_PREFS, Context.MODE_PRIVATE)
        val key = minutesKey(appWidgetId)
        return PomodoroConfig.orDefault(if (prefs.contains(key)) prefs.getInt(key, 0) else null)
    }

    fun isConfigured(context: Context, appWidgetId: Int): Boolean =
        context.getSharedPreferences(CONFIG_PREFS, Context.MODE_PRIVATE).contains(minutesKey(appWidgetId))

    fun setMinutes(context: Context, appWidgetId: Int, minutes: Int) {
        context.getSharedPreferences(CONFIG_PREFS, Context.MODE_PRIVATE).edit()
            .putInt(minutesKey(appWidgetId), PomodoroConfig.clamp(minutes)).apply()
    }

    fun remove(context: Context, appWidgetIds: IntArray) {
        val editor = context.getSharedPreferences(CONFIG_PREFS, Context.MODE_PRIVATE).edit()
        appWidgetIds.forEach { editor.remove(minutesKey(it)) }
        editor.apply()
    }

    /** Start: the timer, the `pomodoro_started` event and the "done" alarm. */
    fun start(context: Context, minutes: Int, nowMs: Long = System.currentTimeMillis()) {
        val previous = state(context)
        val state = PomodoroState.start(nowMs, minutes)
        write(context, state) { queue ->
            // Starting over a finished, not yet counted Pomodoro counts it first.
            val q = if (previous != null && !previous.finishedRecorded &&
                previous.statusAt(nowMs) == PomodoroStatus.DONE
            ) PomodoroEvents.finished(queue, nowMs) else queue
            PomodoroEvents.started(q, state.minutes, nowMs)
        }
        PomodoroAlarm.schedule(context, state)
    }

    /** Stop (running) or Reset (done): back to idle; a done, uncounted Pomodoro is counted. */
    fun stop(context: Context, nowMs: Long = System.currentTimeMillis()) {
        val previous = state(context)
        val countFinished = previous != null && !previous.finishedRecorded &&
            previous.statusAt(nowMs) == PomodoroStatus.DONE
        write(context, null, if (countFinished) { q -> PomodoroEvents.finished(q, nowMs) } else null)
        PomodoroAlarm.cancel(context)
        PomodoroAlarm.cancelNotification(context)
    }
}

/**
 * "Pomodoro done" without the app: an AlarmManager alarm at the end, exact
 * when "Alarms & reminders" is allowed (`SCHEDULE_EXACT_ALARM`, the same
 * permission and fallback as the reminders and the focus Do Not Disturb),
 * inexact otherwise (it may then arrive a few minutes late). The receiver
 * posts the notification, counts the finish and redraws the widgets. Alarms
 * do not survive a reboot, so BOOT_COMPLETED re-arms a running one from the
 * stored timestamps (or finishes it at once if it ended meanwhile).
 */
object PomodoroAlarm {
    private const val TAG = "HabitQuestWidgets"
    const val ACTION_DONE = "ro.csm.perseveo.widgets.POMODORO_DONE"
    private const val EXTRA_STARTED_AT = "startedAtMs"
    private const val CHANNEL_ID = "perseveo_pomodoro"
    private const val NOTIFICATION_ID = 73_170_001

    private fun intent(context: Context, startedAtMs: Long?): PendingIntent {
        val i = Intent(context, PomodoroAlarmReceiver::class.java).setAction(ACTION_DONE)
        if (startedAtMs != null) i.putExtra(EXTRA_STARTED_AT, startedAtMs)
        return PendingIntent.getBroadcast(
            context, 0, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun schedule(context: Context, state: PomodoroState) {
        val am = context.getSystemService(AlarmManager::class.java) ?: return
        val pi = intent(context, state.startedAtMs)
        try {
            if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, state.endMs, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, state.endMs, pi)
            }
        } catch (e: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, state.endMs, pi)
        }
    }

    fun cancel(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(intent(context, null))
    }

    fun cancelNotification(context: Context) {
        context.getSystemService(NotificationManager::class.java)?.cancel(NOTIFICATION_ID)
    }

    /** The alarm fired (or the phone restarted): finish, re-arm, or ignore a stale alarm. */
    fun onAlarm(context: Context, startedAtMs: Long?, nowMs: Long = System.currentTimeMillis()) {
        val state = PomodoroStore.state(context) ?: return
        // A stopped or restarted timer: this alarm is not for it.
        if (startedAtMs != null && startedAtMs != state.startedAtMs) return
        if (state.statusAt(nowMs) == PomodoroStatus.RUNNING) {
            schedule(context, state) // after a reboot, or an early inexact alarm
            return
        }
        if (!state.finishedRecorded) {
            PomodoroStore.write(context, state.copy(finishedRecorded = true)) { q ->
                PomodoroEvents.finished(q, nowMs)
            }
            notifyDone(context, state)
        }
    }

    /** Redraws the Pomodoro widgets from any thread (fire and forget). */
    fun refreshWidgets(context: Context) {
        val app = context.applicationContext
        CoroutineScope(SupervisorJob() + Dispatchers.Default).launch {
            refreshPomodoroWidgets(app)
        }
    }

    private fun notifyDone(context: Context, state: PomodoroState) {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            Log.i(TAG, "Pomodoro done; notifications are not allowed")
            return
        }
        val nm = context.getSystemService(NotificationManager::class.java) ?: return
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    context.getString(R.string.widget_pomodoro_channel),
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply { description = context.getString(R.string.widget_pomodoro_channel_description) },
            )
        }
        val open = PendingIntent.getActivity(
            context, 1,
            Intent(Intent.ACTION_VIEW, Uri.parse(PomodoroContract.POMODORO_URI), context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL_ID)
        else Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH)
        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_habit_quest)
            .setContentTitle(context.getString(R.string.widget_pomodoro_notification_title))
            .setContentText(context.getString(R.string.widget_pomodoro_notification_body, state.minutes))
            .setContentIntent(open)
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_ALARM)
            .build()
        try {
            nm.notify(NOTIFICATION_ID, notification)
        } catch (e: SecurityException) {
            Log.w(TAG, "Could not post the Pomodoro notification", e)
        }
    }

    internal fun startedAtFrom(intent: Intent?): Long? =
        if (intent?.hasExtra(EXTRA_STARTED_AT) == true) intent.getLongExtra(EXTRA_STARTED_AT, 0L) else null
}

/** The "done" alarm, and BOOT_COMPLETED / MY_PACKAGE_REPLACED to re-arm a running Pomodoro. */
class PomodoroAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val app = context.applicationContext
        val startedAt = PomodoroAlarm.startedAtFrom(intent)
        val action = intent?.action
        val pending = goAsync()
        CoroutineScope(SupervisorJob() + Dispatchers.Default).launch {
            try {
                when (action) {
                    PomodoroAlarm.ACTION_DONE -> PomodoroAlarm.onAlarm(app, startedAt)
                    Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED ->
                        PomodoroAlarm.onAlarm(app, null)
                }
                refreshPomodoroWidgets(app)
            } catch (e: Exception) {
                Log.w("HabitQuestWidgets", "Pomodoro alarm failed", e)
            } finally {
                pending.finish()
            }
        }
    }
}
