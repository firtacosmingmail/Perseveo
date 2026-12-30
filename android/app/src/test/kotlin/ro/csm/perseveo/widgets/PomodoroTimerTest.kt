package ro.csm.perseveo.widgets

import org.json.JSONArray
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PomodoroTimerTest {
    private val start = 1_766_739_600_000L // 2025-12-26T09:00:00Z

    @Test
    fun startStoresTimestampsAndCountsDown() {
        val s = PomodoroState.start(start, 50)
        assertEquals(start, s.startedAtMs)
        assertEquals(3000, s.lengthSeconds)
        assertEquals(start + 3_000_000L, s.endMs)
        assertEquals(PomodoroStatus.RUNNING, s.statusAt(start))
        assertEquals(40 * 60_000L, s.remainingMs(start + 10 * 60_000L))
        assertEquals(PomodoroStatus.DONE, s.statusAt(s.endMs))
        assertEquals(0L, s.remainingMs(s.endMs + 5_000L))
        // The clock moved back: never more than the length.
        assertEquals(3_000_000L, s.remainingMs(start - 60_000L))
    }

    @Test
    fun startClampsTheLength() {
        assertEquals(180 * 60, PomodoroState.start(start, 999).lengthSeconds)
        assertEquals(60, PomodoroState.start(start, 0).lengthSeconds)
    }

    @Test
    fun stateRoundTripsAndBadJsonIsIdle() {
        val s = PomodoroState(start, 1500, finishedRecorded = true)
        assertEquals(s, PomodoroState.parse(s.toJson()))
        assertNull(PomodoroState.parse(null))
        assertNull(PomodoroState.parse(""))
        assertNull(PomodoroState.parse("nope"))
        assertNull(PomodoroState.parse("""{"startedAtMs": 1}"""))
        assertNull(PomodoroState.parse("""{"startedAtMs": 1, "lengthSeconds": 0}"""))
        // Written by the app (Dart): same keys.
        assertEquals(
            PomodoroState(5L, 60, false),
            PomodoroState.parse("""{"startedAtMs":5,"lengthSeconds":60,"finishedRecorded":false}"""),
        )
    }

    @Test
    fun configPresetsDefaultAndCustom() {
        assertEquals(listOf(25, 50, 90), PomodoroConfig.PRESETS)
        assertEquals(50, PomodoroConfig.orDefault(null))
        assertEquals(50, PomodoroConfig.orDefault(0))
        assertEquals(25, PomodoroConfig.orDefault(25))
        assertEquals(180, PomodoroConfig.orDefault(500))
        assertEquals(42, PomodoroConfig.parseCustom(" 42 "))
        assertNull(PomodoroConfig.parseCustom("0"))
        assertNull(PomodoroConfig.parseCustom("181"))
        assertNull(PomodoroConfig.parseCustom("abc"))
        assertNull(PomodoroConfig.parseCustom(null))
    }

    @Test
    fun eventsAppendAndAreCapped() {
        var q: String? = null
        q = PomodoroEvents.started(q, 50, 1L)
        q = PomodoroEvents.finished(q, 2L)
        val list = JSONArray(q)
        assertEquals(2, list.length())
        assertEquals("pomodoro_started", list.getJSONObject(0).getString("type"))
        assertEquals(50, list.getJSONObject(0).getInt("minutes"))
        assertEquals("pomodoro_finished", list.getJSONObject(1).getString("type"))
        // A broken queue starts over; the queue keeps the newest MAX_EVENTS.
        assertEquals(1, JSONArray(PomodoroEvents.finished("{bad", 3L)).length())
        var big: String? = null
        repeat(PomodoroContract.MAX_EVENTS + 5) { big = PomodoroEvents.finished(big, it.toLong()) }
        val capped = JSONArray(big)
        assertEquals(PomodoroContract.MAX_EVENTS, capped.length())
        assertEquals(5L, capped.getJSONObject(0).getLong("at"))
    }

    @Test
    fun plusGateReadsOnlyTheAppsFlag() {
        assertTrue(PlusGate.isLocked("""{"version":5,"widgetsLocked":true}"""))
        assertFalse(PlusGate.isLocked("""{"version":5,"widgetsLocked":false}"""))
        // Missing field (older snapshot, the redraw right after an update) = NOT locked.
        assertFalse(PlusGate.isLocked("""{"version":4,"state":"ok"}"""))
        assertFalse(PlusGate.isLocked(null))
        assertFalse(PlusGate.isLocked("garbage"))
        assertEquals("perseveo://plus?widget=pomodoro", PlusGate.lockedUri(PlusGate.KIND_POMODORO))
    }
}
