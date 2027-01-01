package ro.csm.perseveo.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.os.SystemClock
import android.util.TypedValue
import android.widget.RemoteViews
import androidx.compose.runtime.Composable
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.Action
import androidx.glance.action.ActionParameters
import androidx.glance.action.clickable
import androidx.glance.appwidget.AndroidRemoteViews
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.state.updateAppWidgetState
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.width
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import ro.csm.perseveo.R

/**
 * "Pomodoro" (Plus): Start runs a countdown right on the home screen, no time
 * block and no app needed (docs/WIDGETS.md › Pomodoro widget). The length is
 * chosen per widget in [PomodoroConfigActivity] (default 50 min). While
 * running, a RemoteViews [android.widget.Chronometer] counts down to
 * `startedAt + length` and Stop is offered; at the end "Done" and Reset (and
 * a "Pomodoro done" notification from [PomodoroAlarm]). The body opens
 * `perseveo://pomodoro`, the in-app view of the same timer.
 */
class PomodoroWidget : GlanceAppWidget() {

    override val stateDefinition = HomeWidgetGlanceStateDefinition()

    override val sizeMode = SizeMode.Responsive(setOf(ROW, SMALL))

    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val appWidgetId = try {
            GlanceAppWidgetManager(context).getAppWidgetId(id)
        } catch (e: Exception) {
            AppWidgetManager.INVALID_APPWIDGET_ID
        }
        provideContent {
            val prefs = currentState<HomeWidgetGlanceState>().preferences
            val context = LocalContext.current
            val minutes = PomodoroStore.minutes(context, appWidgetId)
            val locked = PlusGate.isLocked(prefs.getString(WidgetContract.SNAPSHOT_KEY, null))
            val state = PomodoroState.parse(prefs.getString(PomodoroContract.STATE_KEY, null))
            // Locked never counts: a static sample time beneath the lock line,
            // even when a timer started before the account became free is stored.
            when (val render = TimerRenderPlan.pomodoro(locked, state, minutes, System.currentTimeMillis())) {
                is TimerRender.Locked -> LockedTimerWidget(
                    kind = PlusGate.KIND_POMODORO,
                    title = context.getString(R.string.widget_pomodoro_title),
                    render = render,
                    compact = LocalSize.current.height < SMALL.height,
                )
                else -> PomodoroContent(render, interactive = true)
            }
        }
    }

    /** Generated gallery preview on Android 15+ (the idle widget, 50 min). */
    override suspend fun providePreview(context: Context, widgetCategory: Int) {
        provideContent { PomodoroContent(TimerRender.Idle(PomodoroConfig.DEFAULT_MINUTES), interactive = false) }
    }

    companion object {
        /** The compact one-row widget (4×1). */
        val ROW = DpSize(180.dp, 40.dp)

        /** 2×2 and taller: the stacked layout. */
        val SMALL = DpSize(110.dp, 110.dp)
    }
}

@Composable
private fun PomodoroContent(render: TimerRender, interactive: Boolean) {
    val context = LocalContext.current
    val compact = LocalSize.current.height < PomodoroWidget.SMALL.height
    val status = when (render) {
        is TimerRender.Running -> PomodoroStatus.RUNNING
        TimerRender.Done -> PomodoroStatus.DONE
        // Locked never reaches here (LockedTimerWidget); Idle.
        else -> PomodoroStatus.IDLE
    }
    val body = GlanceModifier
        .fillMaxSize()
        .appWidgetBackground()
        .cornerRadius(20.dp)
        .background(WidgetColors.background)
    val open = openAppAction(context, PomodoroContract.POMODORO_URI)
    val button: Pair<String, Action>? = if (!interactive) null else when (status) {
        PomodoroStatus.IDLE -> context.getString(R.string.widget_pomodoro_start) to
            actionRunCallback<StartPomodoroAction>()
        PomodoroStatus.RUNNING -> context.getString(R.string.widget_pomodoro_stop) to
            actionRunCallback<StopPomodoroAction>()
        PomodoroStatus.DONE -> context.getString(R.string.widget_pomodoro_reset) to
            actionRunCallback<StopPomodoroAction>()
    }
    // The gallery preview shows a (non-clickable) Start.
    val label = button?.first ?: context.getString(R.string.widget_pomodoro_start)
    val title = when (status) {
        PomodoroStatus.IDLE -> context.getString(R.string.widget_pomodoro_title)
        PomodoroStatus.RUNNING -> context.getString(
            R.string.widget_pomodoro_running,
            (render as TimerRender.Running).minutes,
        )
        PomodoroStatus.DONE -> context.getString(R.string.widget_pomodoro_done)
    }

    if (compact) {
        Row(modifier = body, verticalAlignment = Alignment.CenterVertically) {
            Box(GlanceModifier.width(6.dp).fillMaxHeight().background(WidgetColors.primary)) {}
            Column(
                modifier = GlanceModifier.defaultWeight().padding(start = 10.dp).clickable(open),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(title, maxLines = 1, style = TextStyle(color = WidgetColors.secondaryText, fontSize = 12.sp))
                TimeText(render, 22.sp)
            }
            PillButton(label, button?.second, GlanceModifier.padding(end = 8.dp))
        }
    } else {
        Column(
            modifier = body.padding(10.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(
                modifier = GlanceModifier.defaultWeight().clickable(open),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    title,
                    maxLines = 1,
                    style = TextStyle(
                        color = WidgetColors.secondaryText,
                        fontSize = 12.sp,
                        textAlign = TextAlign.Center,
                    ),
                )
                Spacer(GlanceModifier.height(2.dp))
                TimeText(render, 30.sp)
                if (status == PomodoroStatus.DONE) {
                    Text(
                        context.getString(R.string.widget_pomodoro_done_hint),
                        maxLines = 1,
                        style = TextStyle(color = WidgetColors.secondaryText, fontSize = 11.sp),
                    )
                }
            }
            PillButton(label, button?.second, GlanceModifier)
        }
    }
}

/**
 * The countdown (running; the only Chronometer, see
 * [TimerRender.startsChronometer]), "00:00" (done) or the configured minutes
 * (idle). Never called for [TimerRender.Locked].
 */
@Composable
private fun TimeText(render: TimerRender, size: TextUnit) {
    val context = LocalContext.current
    when (render) {
        is TimerRender.Running -> AndroidRemoteViews(pomodoroChronometer(context, render.endMs, size))
        TimerRender.Done -> Text(
            "00:00",
            style = TextStyle(color = WidgetColors.primary, fontSize = size, fontWeight = FontWeight.Bold),
        )
        is TimerRender.Idle -> Text(
            context.getString(R.string.widget_pomodoro_minutes, render.minutes),
            maxLines = 1,
            style = TextStyle(color = WidgetColors.onSurface, fontSize = size, fontWeight = FontWeight.Bold),
        )
        is TimerRender.Locked -> Text(
            render.sampleTime,
            maxLines = 1,
            style = TextStyle(color = WidgetColors.outline, fontSize = size, fontWeight = FontWeight.Bold),
        )
    }
}

@Composable
private fun PillButton(label: String, action: Action?, modifier: GlanceModifier) {
    var m = modifier
        .cornerRadius(18.dp)
        .background(WidgetColors.primary)
        .padding(horizontal = 16.dp, vertical = 8.dp)
    if (action != null) m = m.clickable(action)
    Box(modifier = m, contentAlignment = Alignment.Center) {
        Text(
            label,
            maxLines = 1,
            style = TextStyle(color = WidgetColors.background, fontSize = 14.sp, fontWeight = FontWeight.Medium),
        )
    }
}

/**
 * A countdown Chronometer to [endMs] on the elapsed-realtime clock (like the
 * Focus widget), so it ticks with no widget update. The end alarm redraws
 * the widget into "Done" before it would go negative.
 */
private fun pomodoroChronometer(context: Context, endMs: Long, size: TextUnit): RemoteViews {
    val base = SystemClock.elapsedRealtime() + (endMs - System.currentTimeMillis())
    val night = (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
        Configuration.UI_MODE_NIGHT_YES
    return RemoteViews(context.packageName, R.layout.widget_focus_chronometer_compact).apply {
        setChronometer(R.id.focus_chronometer, base, null, true)
        setChronometerCountDown(R.id.focus_chronometer, true)
        setTextColor(R.id.focus_chronometer, if (night) 0xFFB39DFF.toInt() else 0xFF7C4DFF.toInt())
        setTextViewTextSize(R.id.focus_chronometer, TypedValue.COMPLEX_UNIT_SP, size.value)
    }
}

/** Redraws every Pomodoro widget with a fresh state (re-reads the shared prefs). */
suspend fun refreshPomodoroWidgets(context: Context) {
    val manager = GlanceAppWidgetManager(context)
    val widget = PomodoroWidget()
    manager.getGlanceIds(PomodoroWidget::class.java).forEach { id ->
        try {
            updateAppWidgetState(context, HomeWidgetGlanceStateDefinition(), id) { it }
            widget.update(context, id)
        } catch (e: Exception) {
            android.util.Log.w("HabitQuestWidgets", "Could not update a Pomodoro widget", e)
        }
    }
}

/** Glance action: Start, with this widget's length. Ignored while locked. */
class StartPomodoroAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val prefs = context.getSharedPreferences(WidgetContract.PREFERENCES_NAME, Context.MODE_PRIVATE)
        if (PlusGate.isLocked(prefs.getString(WidgetContract.SNAPSHOT_KEY, null))) return
        val appWidgetId = GlanceAppWidgetManager(context).getAppWidgetId(glanceId)
        PomodoroStore.start(context, PomodoroStore.minutes(context, appWidgetId))
        refreshPomodoroWidgets(context)
    }
}

/** Glance action: Stop (running) or Reset (done). */
class StopPomodoroAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        PomodoroStore.stop(context)
        refreshPomodoroWidgets(context)
    }
}

class PomodoroWidgetReceiver : HomeWidgetGlanceWidgetReceiver<PomodoroWidget>() {
    override val glanceAppWidget = PomodoroWidget()

    override fun previewFingerprint(context: Context): String = "pomodoro-v1"

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        super.onDeleted(context, appWidgetIds)
        PomodoroStore.remove(context, appWidgetIds)
    }
}
