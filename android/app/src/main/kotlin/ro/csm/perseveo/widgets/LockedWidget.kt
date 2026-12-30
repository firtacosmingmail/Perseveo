package ro.csm.perseveo.widgets

import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.ColorFilter
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.LocalContext
import androidx.glance.action.clickable
import androidx.glance.appwidget.cornerRadius
import androidx.glance.background
import androidx.glance.color.ColorProvider
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.semantics.contentDescription
import androidx.glance.semantics.semantics
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import ro.csm.perseveo.R

/** The calm veil over a locked widget's sample (light and dark). */
private val lockedScrim = ColorProvider(day = Color(0xB3FFFBFF), night = Color(0xB31D1B22))

/**
 * The locked Plus preview (docs/WIDGETS.md › Plus gate): [sample] (the
 * widget's own content with sample data, never the user's) dimmed under a
 * veil, a lock and "Unlock with Plus". The veil covers the whole widget and
 * opens `perseveo://plus?widget=<kind>`, so a tap anywhere goes to the Plus
 * screen (the sample's own buttons are never reachable).
 */
@Composable
fun LockedWidget(kind: String, sample: @Composable () -> Unit) {
    val context = LocalContext.current
    Box(modifier = GlanceModifier.fillMaxSize()) {
        sample()
        Box(
            modifier = GlanceModifier
                .fillMaxSize()
                .cornerRadius(20.dp)
                .background(lockedScrim)
                .clickable(openAppAction(context, PlusGate.lockedUri(kind)))
                .semantics { contentDescription = context.getString(R.string.widget_locked_description) },
            contentAlignment = Alignment.Center,
        ) {
            Row(
                modifier = GlanceModifier
                    .cornerRadius(16.dp)
                    .background(WidgetColors.surface)
                    .padding(horizontal = 12.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Image(
                    provider = ImageProvider(R.drawable.widget_lock),
                    contentDescription = null,
                    modifier = GlanceModifier.size(16.dp),
                    colorFilter = ColorFilter.tint(WidgetColors.primary),
                )
                Spacer(GlanceModifier.width(6.dp))
                Text(
                    text = context.getString(R.string.widget_locked_unlock),
                    maxLines = 1,
                    style = TextStyle(
                        color = WidgetColors.primary,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.Medium,
                    ),
                )
            }
        }
    }
}
