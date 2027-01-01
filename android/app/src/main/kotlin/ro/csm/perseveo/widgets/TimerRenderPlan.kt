package ro.csm.perseveo.widgets

import java.util.Locale

/**
 * What a timer widget (Pomodoro, Focus) draws, decided before any view is
 * built (docs/WIDGETS.md › Plus gate › Timer widgets). Pure, so
 * `TimerRenderPlanTest` checks it on the JVM.
 *
 * The rule: a locked widget never counts. It gets [Locked] (a static,
 * dimmed sample time laid out beneath the lock line), whatever timer is
 * stored; only [Running] starts a Chronometer.
 */
sealed class TimerRender {
    /** True only for [Running]: the one state that builds a ticking Chronometer. */
    open val startsChronometer: Boolean get() = false

    /** Locked (free account): the static [sampleTime], never a live timer, no Start/Stop. */
    data class Locked(val sampleTime: String) : TimerRender()

    /** Unlocked, no timer: the configured [minutes] and Start. */
    data class Idle(val minutes: Int) : TimerRender()

    /** Unlocked and counting down to [endMs]: the Chronometer and Stop. */
    data class Running(val endMs: Long, val minutes: Int) : TimerRender() {
        override val startsChronometer: Boolean get() = true
    }

    /** Unlocked and finished: "00:00" and Reset. */
    object Done : TimerRender()
}

object TimerRenderPlan {
    /** The Focus widget's locked sample: a classic 25-minute session, static. */
    const val FOCUS_SAMPLE_MINUTES = 25

    /**
     * The Pomodoro widget: [locked] wins over everything, so a timer started
     * before the account became free (a stored [state]) is ignored visually.
     * The stored timer itself is left alone (see docs/WIDGETS.md): its one
     * end alarm still fires once.
     */
    fun pomodoro(locked: Boolean, state: PomodoroState?, minutes: Int, nowMs: Long): TimerRender {
        if (locked) return TimerRender.Locked(sampleTime(minutes))
        if (state == null) return TimerRender.Idle(minutes)
        return when (state.statusAt(nowMs)) {
            PomodoroStatus.RUNNING -> TimerRender.Running(state.endMs, state.minutes)
            else -> TimerRender.Done
        }
    }

    /** The Focus widget when locked: a static 25:00, whatever session is stored. */
    fun focusLocked(): TimerRender.Locked = TimerRender.Locked(sampleTime(FOCUS_SAMPLE_MINUTES))

    /** [minutes] as a timer face: "50:00", "5:00", or "1:30:00" from an hour (like the Chronometer). */
    fun sampleTime(minutes: Int): String {
        val m = minutes.coerceAtLeast(0)
        return if (m >= 60) String.format(Locale.US, "%d:%02d:00", m / 60, m % 60)
        else String.format(Locale.US, "%d:00", m)
    }
}
