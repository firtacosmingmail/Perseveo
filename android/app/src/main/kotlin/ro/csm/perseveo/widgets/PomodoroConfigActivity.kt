package ro.csm.perseveo.widgets

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.EditText
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import ro.csm.perseveo.R

/**
 * Configuration screen of the Pomodoro widget: shown when the widget is
 * placed, and again from the launcher's "Reconfigure" on Android 12+
 * (`widgetFeatures="reconfigurable"`). Presets 25 / 50 / 90 minutes or a
 * custom value (1–180); default 50. Stored per `appWidgetId`
 * ([PomodoroStore]). A running Pomodoro keeps its length; the new one
 * applies to the next Start.
 */
class PomodoroConfigActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Backing out cancels the placement (the launcher removes the widget).
        setResult(RESULT_CANCELED)
        appWidgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        setContentView(R.layout.activity_pomodoro_config)
        val current = PomodoroStore.minutes(this, appWidgetId)
        bind(R.id.pomodoro_option_25, R.id.pomodoro_check_25, 25, current)
        bind(R.id.pomodoro_option_50, R.id.pomodoro_check_50, 50, current)
        bind(R.id.pomodoro_option_90, R.id.pomodoro_check_90, 90, current)
        val custom = findViewById<EditText>(R.id.pomodoro_custom)
        if (current !in PomodoroConfig.PRESETS) custom.setText(current.toString())
        findViewById<View>(R.id.pomodoro_custom_save).setOnClickListener {
            val minutes = PomodoroConfig.parseCustom(custom.text?.toString())
            if (minutes == null) {
                custom.error = getString(R.string.widget_pomodoro_config_invalid)
            } else {
                choose(minutes)
            }
        }
    }

    private fun bind(optionId: Int, checkId: Int, minutes: Int, current: Int) {
        findViewById<View>(checkId).visibility = if (minutes == current) View.VISIBLE else View.INVISIBLE
        findViewById<View>(optionId).setOnClickListener { choose(minutes) }
    }

    private fun choose(minutes: Int) {
        val app = applicationContext
        PomodoroStore.setMinutes(app, appWidgetId, minutes)
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId))
        // Draw it now: the system does not always send onUpdate after a configuration.
        CoroutineScope(SupervisorJob() + Dispatchers.Default).launch { refreshPomodoroWidgets(app) }
        finish()
    }
}
