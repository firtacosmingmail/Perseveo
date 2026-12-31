package ro.csm.perseveo.widgets

import org.json.JSONArray
import org.json.JSONObject

/**
 * Pure helpers of the Pomodoro widget (docs/WIDGETS.md › Pomodoro widget),
 * unit-tested in `PomodoroTimerTest`. No Android types, so they run on the
 * JVM.
 *
 * The timer is stored as two timestamps under [PomodoroContract.STATE_KEY]
 * (`{"startedAtMs", "lengthSeconds", "finishedRecorded"}`) in
 * `HomeWidgetPreferences`, the same file the app reads through home_widget,
 * so it survives app kills and reboots. Missing = idle.
 */
object PomodoroContract {
    const val STATE_KEY = "hq_pomodoro_v1"
    const val EVENTS_KEY = "hq_widget_events_v1"
    const val POMODORO_URI = "perseveo://pomodoro"

    const val EVENT_STARTED = "pomodoro_started"
    const val EVENT_FINISHED = "pomodoro_finished"

    /** At most this many queued analytics events are kept (oldest dropped). */
    const val MAX_EVENTS = 50
}

enum class PomodoroStatus { IDLE, RUNNING, DONE }

data class PomodoroState(
    val startedAtMs: Long,
    val lengthSeconds: Int,
    val finishedRecorded: Boolean = false,
) {
    val endMs: Long get() = startedAtMs + lengthSeconds * 1000L
    val minutes: Int get() = Math.round(lengthSeconds / 60.0).toInt()

    fun statusAt(nowMs: Long): PomodoroStatus =
        if (nowMs < endMs) PomodoroStatus.RUNNING else PomodoroStatus.DONE

    /** Milliseconds left, between 0 and the length (a clock moved back never adds time). */
    fun remainingMs(nowMs: Long): Long = (endMs - nowMs).coerceIn(0L, lengthSeconds * 1000L)

    fun toJson(): String = JSONObject()
        .put("startedAtMs", startedAtMs)
        .put("lengthSeconds", lengthSeconds)
        .put("finishedRecorded", finishedRecorded)
        .toString()

    companion object {
        fun start(nowMs: Long, minutes: Int) =
            PomodoroState(nowMs, PomodoroConfig.clamp(minutes) * 60)

        /** The stored state, or `null` (idle) when missing or unreadable. */
        fun parse(raw: String?): PomodoroState? {
            if (raw.isNullOrBlank()) return null
            return try {
                val o = JSONObject(raw)
                if (!o.has("startedAtMs") || !o.has("lengthSeconds")) return null
                val length = o.optInt("lengthSeconds", 0)
                if (length <= 0) return null
                PomodoroState(o.getLong("startedAtMs"), length, o.optBoolean("finishedRecorded", false))
            } catch (e: Exception) {
                null
            }
        }
    }
}

/** The per-widget length (minutes): presets 25 / 50 / 90 plus a custom value. */
object PomodoroConfig {
    const val DEFAULT_MINUTES = 50
    const val MIN_MINUTES = 1
    const val MAX_MINUTES = 180
    val PRESETS = listOf(25, 50, 90)

    fun clamp(minutes: Int): Int = minutes.coerceIn(MIN_MINUTES, MAX_MINUTES)

    /** A typed custom length: whole minutes within the limits, else `null`. */
    fun parseCustom(text: String?): Int? {
        val n = text?.trim()?.toIntOrNull() ?: return null
        return if (n in MIN_MINUTES..MAX_MINUTES) n else null
    }

    /** A stored value (`null` before configuration) → minutes. */
    fun orDefault(stored: Int?): Int =
        if (stored == null || stored <= 0) DEFAULT_MINUTES else clamp(stored)
}

/** The queue of widget events the app sends to analytics on its next start. */
object PomodoroEvents {
    fun started(queue: String?, minutes: Int, atMs: Long): String =
        append(queue, JSONObject().put("type", PomodoroContract.EVENT_STARTED).put("minutes", minutes).put("at", atMs))

    fun finished(queue: String?, atMs: Long): String =
        append(queue, JSONObject().put("type", PomodoroContract.EVENT_FINISHED).put("at", atMs))

    private fun append(queue: String?, event: JSONObject): String {
        val list = try {
            if (queue.isNullOrBlank()) JSONArray() else JSONArray(queue)
        } catch (e: Exception) {
            JSONArray()
        }
        list.put(event)
        val out = JSONArray()
        val from = maxOf(0, list.length() - PomodoroContract.MAX_EVENTS)
        for (i in from until list.length()) out.put(list.get(i))
        return out.toString()
    }
}

/** The Plus gate (docs/WIDGETS.md › Plus gate): the app decides, the widgets only read the flag. */
object PlusGate {
    /** `widgetsLocked` of the snapshot; missing field, no snapshot or bad JSON = NOT locked. */
    fun isLocked(snapshotJson: String?): Boolean {
        if (snapshotJson.isNullOrBlank()) return false
        return try {
            JSONObject(snapshotJson).optBoolean("widgetsLocked", false)
        } catch (e: Exception) {
            false
        }
    }

    const val KIND_TODAY_HABITS = "today_habits"
    const val KIND_WORK_SPLIT = "work_split"
    const val KIND_FOCUS = "focus"
    const val KIND_POMODORO = "pomodoro"

    /** What a locked widget of [kind] opens: the Plus screen. */
    fun lockedUri(kind: String): String = "perseveo://plus?widget=$kind"
}
