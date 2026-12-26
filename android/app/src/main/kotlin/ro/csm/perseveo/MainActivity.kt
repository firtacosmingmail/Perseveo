package ro.csm.perseveo

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import ro.csm.perseveo.focus.FocusDnd
import ro.csm.perseveo.widgets.PomodoroAlarm

/**
 * Home-screen widget links (`perseveo://open`, `perseveo://quotes`,
 * `perseveo://widget/...`, see docs/WIDGETS.md) must be handled exactly
 * once.
 *
 * A widget tap that starts the app cold becomes the task's root intent, and
 * Android hands that intent again to a re-created activity: after the
 * process was killed in the background (`savedInstanceState != null`) or when
 * the task is relaunched from Recents (`FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY`).
 * Flutter reads the initial route from the intent in `onStart`, so such a
 * replay would open the Quotes screen (or repeat a check-off) again. In those
 * cases the link is replaced by a plain launcher intent before Flutter sees
 * it. Fresh taps (cold start, or `onNewIntent` while running) pass through.
 *
 * Also hosts the "Silence my phone during focus" channel
 * (`ro.csm.perseveo/focus_dnd`, lib/features/focus/silence/focus_dnd.dart)
 * and the reminder check's channel (`ro.csm.perseveo/reminder_settings`,
 * lib/features/notifications/reminder_check/reminder_health.dart): battery
 * optimisation status, the battery and Do Not Disturb screens. It opens the
 * battery optimisation LIST, never the direct "ignore optimisations" request
 * (that needs a Play-restricted permission).
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // The in-app Pomodoro view's Stop (lib/features/pomodoro/pomodoro_service.dart):
        // the app clears the shared state itself; here the "done" alarm and
        // notification are cancelled.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, POMODORO_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "cancel" -> {
                        PomodoroAlarm.cancel(applicationContext)
                        PomodoroAlarm.cancelNotification(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FOCUS_DND_CHANNEL)
            .setMethodCallHandler { call, result ->
                val dnd = FocusDnd(applicationContext)
                when (call.method) {
                    "hasAccess" -> {
                        val granted = dnd.hasAccess()
                        // The focus channel may bypass Do Not Disturb only once granted.
                        if (granted) dnd.ensureFocusChannel()
                        result.success(granted)
                    }
                    "openAccessSettings" -> {
                        try {
                            startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
                        } catch (e: RuntimeException) {
                            startActivity(Intent(Settings.ACTION_SETTINGS))
                        }
                        result.success(null)
                    }
                    "enable" -> {
                        val end = call.argument<Number>("endAtMs")?.toLong()
                        if (end == null) {
                            result.error("bad_args", "endAtMs is required", null)
                        } else {
                            result.success(dnd.enable(end))
                        }
                    }
                    "disable" -> result.success(dnd.disable())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, REMINDER_SETTINGS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isIgnoringBatteryOptimizations" -> {
                        val power = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(power.isIgnoringBatteryOptimizations(packageName))
                    }
                    "manufacturer" -> result.success(Build.MANUFACTURER ?: "")
                    "openBatterySettings" -> {
                        openFirst(
                            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
                            appDetailsIntent(),
                        )
                        result.success(null)
                    }
                    "openDndSettings" -> {
                        openFirst(
                            // Not in the public SDK constants, but present on
                            // AOSP and the big vendors.
                            Intent("android.settings.ZEN_MODE_SETTINGS"),
                            Intent(Settings.ACTION_SOUND_SETTINGS),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun appDetailsIntent(): Intent =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            .setData(Uri.fromParts("package", packageName, null))

    /** Starts the first intent the phone can open, else the Settings app. */
    private fun openFirst(vararg intents: Intent) {
        for (intent in intents) {
            try {
                startActivity(intent)
                return
            } catch (e: RuntimeException) {
                // Try the next one.
            }
        }
        try {
            startActivity(Intent(Settings.ACTION_SETTINGS))
        } catch (e: RuntimeException) {
            // Nothing to open.
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        val launched = intent
        if (launched != null && isWidgetLink(launched) &&
            (savedInstanceState != null ||
                launched.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0)
        ) {
            intent = launcherIntent()
        }
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // The link has been handed to Flutter; keep it out of getIntent().
        if (isWidgetLink(intent)) setIntent(launcherIntent())
    }

    private fun launcherIntent(): Intent =
        Intent(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .setClass(this, MainActivity::class.java)

    private fun isWidgetLink(intent: Intent): Boolean {
        val data = intent.data ?: return false
        return intent.action == Intent.ACTION_VIEW &&
            data.scheme == "perseveo" &&
            data.host in WIDGET_HOSTS
    }

    private companion object {
        const val FOCUS_DND_CHANNEL = "ro.csm.perseveo/focus_dnd"
        const val REMINDER_SETTINGS_CHANNEL = "ro.csm.perseveo/reminder_settings"
        val WIDGET_HOSTS = setOf("open", "quotes", "widget", "calendar", "projects", "focus", "plus", "pomodoro")
        const val POMODORO_CHANNEL = "ro.csm.perseveo/pomodoro"
    }
}
