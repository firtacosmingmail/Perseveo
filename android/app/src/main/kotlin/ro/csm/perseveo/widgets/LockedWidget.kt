package ro.csm.perseveo.widgets

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.ColorFilter
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.LocalSize
import androidx.glance.action.clickable
import androidx.glance.appwidget.appWidgetBackground
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.color.ColorProvider
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.semantics.contentDescription
import androidx.glance.semantics.semantics
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import ro.csm.perseveo.R

/** The calm veil over a locked widget's sample (light and dark). */
private val lockedScrim = ColorProvider(day = Color(0xB3FFFBFF), night = Color(0xB31D1B22))

/** The height of the lock line above a locked widget's sample. */
private val LOCK_LINE_HEIGHT = 30.dp

/**
 * The locked Plus preview (docs/WIDGETS.md › Plus gate): the lock line
 * ("Unlock with Plus") at the top and, BENEATH it, [sample] (the widget's
 * own content with sample data, never the user's) dimmed by a veil. Nothing
 * is drawn on top of the sample's text. The sample is laid out for the
 * space left under the lock line ([LocalSize] is reduced to it). The whole
 * widget opens `perseveo://plus?widget=<kind>`, so a tap anywhere goes to
 * the Plus screen (the sample's own buttons are never reachable).
 *
 * The timer widgets (Pomodoro, Focus) use [LockedTimerWidget] instead: a
 * list-like sample fits under a lock line, a countdown does not.
 */
@Composable
fun LockedWidget(kind: String, sample: @Composable () -> Unit) {
    val context = LocalContext.current
    val size = LocalSize.current
    val sampleSize = DpSize(size.width, (size.height - LOCK_LINE_HEIGHT).coerceAtLeast(0.dp))
    Column(
        modifier = GlanceModifier
            .fillMaxSize()
            .cornerRadius(20.dp)
            .background(WidgetColors.background)
            .clickable(openAppAction(context, PlusGate.lockedUri(kind)))
            .semantics { contentDescription = context.getString(R.string.widget_locked_description) },
    ) {
        Box(
            modifier = GlanceModifier.fillMaxWidth().height(LOCK_LINE_HEIGHT).padding(horizontal = 12.dp),
            contentAlignment = Alignment.Center,
        ) {
            LockLine()
        }
        Box(modifier = GlanceModifier.fillMaxWidth().defaultWeight()) {
            CompositionLocalProvider(LocalSize provides sampleSize) { sample() }
            // The veil dims the sample and takes every tap (to the Plus screen).
            Box(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .cornerRadius(20.dp)
                    .background(lockedScrim)
                    .clickable(openAppAction(context, PlusGate.lockedUri(kind))),
            ) {}
        }
    }
}

/**
 * The locked timer widgets (Pomodoro, Focus; docs/WIDGETS.md › Plus gate ›
 * Timer widgets): the lock line and, beneath it, the static dimmed
 * [render] sample time. No Chronometer, no Start/Stop: nothing counts.
 * [compact] is the one-row (4×1) layout: the lock line, then
 * "[title] · 50:00"; the stacked (2×2+) layout: the title, the lock line,
 * then the big dimmed time.
 */
@Composable
fun LockedTimerWidget(kind: String, title: String, render: TimerRender.Locked, compact: Boolean) {
    val context = LocalContext.current
    val body = GlanceModifier
        .fillMaxSize()
        .appWidgetBackground()
        .cornerRadius(20.dp)
        .background(WidgetColors.background)
        .clickable(openAppAction(context, PlusGate.lockedUri(kind)))
        .semantics { contentDescription = context.getString(R.string.widget_locked_description) }
    if (compact) {
        Row(modifier = body, verticalAlignment = Alignment.CenterVertically) {
            Box(GlanceModifier.width(6.dp).fillMaxHeight().background(WidgetColors.outline)) {}
            Column(
                modifier = GlanceModifier.defaultWeight().padding(horizontal = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                LockLine(iconSize = 14, fontSize = 12)
                Text(
                    "$title · ${render.sampleTime}",
                    maxLines = 1,
                    style = TextStyle(
                        color = WidgetColors.outline,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                )
            }
        }
    } else {
        Column(
            modifier = body.padding(10.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                title,
                maxLines = 1,
                style = TextStyle(color = WidgetColors.secondaryText, fontSize = 12.sp, textAlign = TextAlign.Center),
            )
            Spacer(GlanceModifier.height(6.dp))
            LockLine()
            Spacer(GlanceModifier.height(6.dp))
            Text(
                render.sampleTime,
                maxLines = 1,
                style = TextStyle(
                    color = WidgetColors.outline,
                    fontSize = 30.sp,
                    fontWeight = FontWeight.Bold,
                    textAlign = TextAlign.Center,
                ),
            )
        }
    }
}

/** A lock and "Unlock with Plus" in a soft pill. */
@Composable
private fun LockLine(iconSize: Int = 16, fontSize: Int = 13) {
    val context = LocalContext.current
    Row(
        modifier = GlanceModifier
            .cornerRadius(16.dp)
            .background(WidgetColors.surface)
            .padding(horizontal = 10.dp, vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Image(
            provider = ImageProvider(R.drawable.widget_lock),
            contentDescription = null,
            modifier = GlanceModifier.size(iconSize.dp),
            colorFilter = ColorFilter.tint(WidgetColors.primary),
        )
        Spacer(GlanceModifier.width(6.dp))
        Text(
            text = context.getString(R.string.widget_locked_unlock),
            maxLines = 1,
            style = TextStyle(
                color = WidgetColors.primary,
                fontSize = fontSize.sp,
                fontWeight = FontWeight.Medium,
            ),
        )
    }
}
