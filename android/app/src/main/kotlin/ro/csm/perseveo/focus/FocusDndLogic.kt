package ro.csm.perseveo.focus

import java.util.Locale

/**
 * The pure decisions of "Silence my phone during focus" (docs/FOCUS.md
 * "Silence my phone"), kept free of Android types so they are unit tested on
 * the JVM (`FocusDndLogicTest`). The filter values are the ones of
 * `NotificationManager.INTERRUPTION_FILTER_*`.
 */
object FocusDndLogic {
    const val FILTER_UNKNOWN = 0
    const val FILTER_ALL = 1
    const val FILTER_PRIORITY = 2
    const val FILTER_NONE = 3
    const val FILTER_ALARMS = 4

    /** Android 15 (API 35): an AutomaticZenRule instead of the global filter. */
    const val RULE_MIN_SDK = 35

    fun usesRule(sdkInt: Int): Boolean = sdkInt >= RULE_MIN_SDK

    /**
     * Android < 15: whether the app may switch to priority-only now. Only from
     * "all notifications": a Do Not Disturb the user turned on themselves (any
     * other filter, or an unknown one) is never overridden.
     */
    fun mayTurnOn(currentFilter: Int): Boolean = currentFilter == FILTER_ALL

    /**
     * Android < 15: the filter to restore at the end, or `null` to leave the
     * current one alone. Only when the filter is still the one the app set
     * (the user did not change it meanwhile), and back to exactly the filter
     * the user had before ([previousFilter]; "all" when it was not recorded).
     */
    fun restoreTo(currentFilter: Int, previousFilter: Int?): Int? {
        if (currentFilter != FILTER_PRIORITY) return null
        val previous = previousFilter ?: FILTER_ALL
        return if (previous == FILTER_UNKNOWN) FILTER_ALL else previous
    }

    /** Whether the session's planned end ([endAtMs]) has come. */
    fun isDue(nowMs: Long, endAtMs: Long): Boolean = nowMs >= endAtMs

    /** "Until 14:30": the rule's condition summary, from local hours/minutes. */
    fun untilSummary(hour: Int, minute: Int): String =
        String.format(Locale.ROOT, "Until %02d:%02d", hour, minute)
}
