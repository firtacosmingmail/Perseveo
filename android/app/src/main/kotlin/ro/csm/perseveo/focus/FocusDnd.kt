package ro.csm.perseveo.focus

import android.app.AlarmManager
import android.app.AutomaticZenRule
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.notification.Condition
import android.service.notification.ZenPolicy
import android.util.Log
import androidx.annotation.RequiresApi
import ro.csm.perseveo.MainActivity
import java.util.Calendar

/**
 * "Silence my phone during focus" (docs/FOCUS.md "Silence my phone"): turns
 * Do Not Disturb on while a focus session runs and back off after.
 *
 * * Android 15+ (API 35): an AutomaticZenRule "Perseveo focus", toggled with
 *   `setAutomaticZenRuleState`. Its ZenPolicy lets priority channels through,
 *   and the app's [CHANNEL_ID] channel (the phase changes and "Block done") is
 *   marked `canBypassDnd`, so Perseveo's own focus alerts still arrive. A Do
 *   Not Disturb the user runs is a separate mode and is never touched.
 * * Older: `setInterruptionFilter(PRIORITY)`, only from "all notifications"
 *   (a user's own Do Not Disturb is never overridden), and at the end back
 *   to exactly the filter the user had, only if it is still ours.
 * * Both need the Do Not Disturb access (`ACCESS_NOTIFICATION_POLICY`);
 *   without it nothing changes.
 * * The end does not depend on Flutter: [enable] arms an alarm at the
 *   session's planned end ([FocusDndReceiver]), re-armed after a reboot.
 *
 * State lives in SharedPreferences, so a restart (or the receiver in a cold
 * process) knows whether the current Do Not Disturb is ours.
 */
class FocusDnd(private val context: Context) {
    private val nm = context.getSystemService(NotificationManager::class.java)
    private val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun hasAccess(): Boolean = nm.isNotificationPolicyAccessGranted

    /** Turns Do Not Disturb on until [endAtMs] (UTC ms). Returns the result name. */
    fun enable(endAtMs: Long): String {
        if (!hasAccess()) return RESULT_NO_ACCESS
        ensureFocusChannel()
        if (FocusDndLogic.isDue(System.currentTimeMillis(), endAtMs)) {
            disable()
            return RESULT_OFF
        }
        try {
            if (FocusDndLogic.usesRule(Build.VERSION.SDK_INT)) {
                val id = ensureRule() ?: return RESULT_UNSUPPORTED
                nm.setAutomaticZenRuleState(id, condition(Condition.STATE_TRUE, endAtMs))
                prefs.edit().putBoolean(KEY_ON, true).putString(KEY_MODE, MODE_RULE).apply()
            } else if (!prefs.getBoolean(KEY_ON, false)) {
                val current = nm.currentInterruptionFilter
                if (!FocusDndLogic.mayTurnOn(current)) {
                    // The user's own Do Not Disturb: leave it, and never turn it off.
                    return RESULT_USER_DND
                }
                prefs.edit()
                    .putInt(KEY_PREVIOUS, current)
                    .putBoolean(KEY_ON, true)
                    .putString(KEY_MODE, MODE_FILTER)
                    .commit()
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
            }
        } catch (e: RuntimeException) {
            Log.w(TAG, "enable failed", e)
            return RESULT_UNSUPPORTED
        }
        prefs.edit().putLong(KEY_END, endAtMs).apply()
        scheduleRestore(endAtMs)
        return RESULT_ON
    }

    /** Turns our Do Not Disturb off (only ours). Returns the result name. */
    fun disable(): String {
        cancelRestore()
        if (!prefs.getBoolean(KEY_ON, false)) return RESULT_OFF
        try {
            if (hasAccess()) {
                when (prefs.getString(KEY_MODE, null)) {
                    MODE_RULE -> if (Build.VERSION.SDK_INT >= FocusDndLogic.RULE_MIN_SDK) {
                        prefs.getString(KEY_RULE_ID, null)?.let { id ->
                            if (nm.getAutomaticZenRule(id) != null) {
                                nm.setAutomaticZenRuleState(id, condition(Condition.STATE_FALSE, null))
                            }
                        }
                    }
                    MODE_FILTER -> {
                        val previous =
                            if (prefs.contains(KEY_PREVIOUS)) prefs.getInt(KEY_PREVIOUS, 0) else null
                        FocusDndLogic.restoreTo(nm.currentInterruptionFilter, previous)
                            ?.let { nm.setInterruptionFilter(it) }
                    }
                }
            }
        } catch (e: RuntimeException) {
            Log.w(TAG, "disable failed", e)
        }
        prefs.edit().remove(KEY_ON).remove(KEY_MODE).remove(KEY_END).remove(KEY_PREVIOUS).apply()
        return RESULT_OFF
    }

    /** The alarm (or a reboot): off when the planned end has come, else re-armed. */
    fun onAlarmOrBoot() {
        if (!prefs.getBoolean(KEY_ON, false)) return
        val end = prefs.getLong(KEY_END, 0L)
        if (FocusDndLogic.isDue(System.currentTimeMillis(), end)) disable() else scheduleRestore(end)
    }

    /**
     * The focus notifications' channel, allowed through Do Not Disturb. The
     * system keeps `canBypassDnd` only for apps with the Do Not Disturb access
     * (and only while the user has not edited the channel), so this runs once
     * the access is there. Same id / name as `MobileNotificationScheduler`.
     */
    fun ensureFocusChannel() {
        if (!hasAccess()) return
        try {
            val existing = nm.getNotificationChannel(CHANNEL_ID)
            if (existing != null && existing.canBypassDnd()) return
            val channel = NotificationChannel(CHANNEL_ID, CHANNEL_NAME, NotificationManager.IMPORTANCE_HIGH)
            channel.description = CHANNEL_DESCRIPTION
            channel.enableVibration(true)
            channel.setBypassDnd(true)
            nm.createNotificationChannel(channel)
        } catch (e: RuntimeException) {
            Log.w(TAG, "focus channel setup failed", e)
        }
    }

    @RequiresApi(35)
    private fun ensureRule(): String? {
        prefs.getString(KEY_RULE_ID, null)?.let { id ->
            if (nm.getAutomaticZenRule(id) != null) return id
        }
        val policy = ZenPolicy.Builder()
            .disallowAllSounds()
            .allowAlarms(true)
            .allowMedia(true)
            .allowRepeatCallers(true)
            .allowPriorityChannels(true)
            .build()
        val rule = AutomaticZenRule.Builder(RULE_NAME, conditionId())
            .setType(AutomaticZenRule.TYPE_OTHER)
            .setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_PRIORITY)
            .setZenPolicy(policy)
            .setConfigurationActivity(ComponentName(context, MainActivity::class.java))
            .setTriggerDescription(RULE_TRIGGER)
            .setManualInvocationAllowed(false)
            .setEnabled(true)
            .build()
        val id = nm.addAutomaticZenRule(rule) ?: return null
        prefs.edit().putString(KEY_RULE_ID, id).apply()
        return id
    }

    private fun conditionId(): Uri =
        Uri.Builder().scheme(Condition.SCHEME).authority(context.packageName).appendPath("focus").build()

    private fun condition(state: Int, endAtMs: Long?): Condition {
        val summary = if (endAtMs == null) {
            "Focus ended"
        } else {
            val c = Calendar.getInstance().apply { timeInMillis = endAtMs }
            FocusDndLogic.untilSummary(c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE))
        }
        return Condition(conditionId(), summary, state)
    }

    private fun restoreIntent(): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST_CODE,
        Intent(context, FocusDndReceiver::class.java).setAction(FocusDndReceiver.ACTION_RESTORE),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** Exact when "Alarms & reminders" is allowed (like the reminders), else inexact. */
    private fun scheduleRestore(atMs: Long) {
        val am = context.getSystemService(AlarmManager::class.java) ?: return
        val pi = restoreIntent()
        try {
            if (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pi)
            }
        } catch (e: SecurityException) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, atMs, pi)
        }
    }

    private fun cancelRestore() {
        context.getSystemService(AlarmManager::class.java)?.cancel(restoreIntent())
    }

    companion object {
        const val CHANNEL_ID = "focus_timer"
        const val CHANNEL_NAME = "Focus timer"
        const val CHANNEL_DESCRIPTION = "Phase changes and \"Block done\" during a focus session"
        const val RULE_NAME = "Perseveo focus"
        const val RULE_TRIGGER = "While a Perseveo focus session runs"

        const val RESULT_ON = "on"
        const val RESULT_OFF = "off"
        const val RESULT_USER_DND = "userDnd"
        const val RESULT_NO_ACCESS = "noAccess"
        const val RESULT_UNSUPPORTED = "unsupported"

        private const val TAG = "PerseveoFocusDnd"
        private const val PREFS = "perseveo_focus_dnd"
        private const val KEY_ON = "on"
        private const val KEY_MODE = "mode"
        private const val KEY_END = "endAtMs"
        private const val KEY_PREVIOUS = "previousFilter"
        private const val KEY_RULE_ID = "ruleId"
        private const val MODE_RULE = "rule"
        private const val MODE_FILTER = "filter"
        private const val REQUEST_CODE = 0x464F44
    }
}
