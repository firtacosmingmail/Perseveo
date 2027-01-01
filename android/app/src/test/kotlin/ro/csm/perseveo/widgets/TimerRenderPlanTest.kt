package ro.csm.perseveo.widgets

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class TimerRenderPlanTest {
    private val start = 1_766_739_600_000L // 2025-12-26T09:00:00Z

    @Test
    fun lockedWithNoTimerShowsTheStaticSample() {
        val r = TimerRenderPlan.pomodoro(locked = true, state = null, minutes = 50, nowMs = start)
        assertEquals(TimerRender.Locked("50:00"), r)
        assertFalse(r.startsChronometer)
    }

    @Test
    fun lockedIgnoresAStoredRunningTimer() {
        // A Pomodoro started before the account became free, still running.
        val running = PomodoroState.start(start, 25)
        assertEquals(PomodoroStatus.RUNNING, running.statusAt(start + 60_000L))
        val r = TimerRenderPlan.pomodoro(locked = true, state = running, minutes = 50, nowMs = start + 60_000L)
        assertEquals(TimerRender.Locked("50:00"), r)
        assertFalse(r.startsChronometer)
    }

    @Test
    fun lockedIgnoresAStoredFinishedTimer() {
        val done = PomodoroState.start(start, 25)
        val r = TimerRenderPlan.pomodoro(locked = true, state = done, minutes = 90, nowMs = done.endMs + 1)
        assertEquals(TimerRender.Locked("1:30:00"), r)
        assertFalse(r.startsChronometer)
    }

    @Test
    fun unlockedKeepsTheCurrentBehaviour() {
        val idle = TimerRenderPlan.pomodoro(locked = false, state = null, minutes = 50, nowMs = start)
        assertEquals(TimerRender.Idle(50), idle)
        assertFalse(idle.startsChronometer)

        val s = PomodoroState.start(start, 25)
        val running = TimerRenderPlan.pomodoro(locked = false, state = s, minutes = 50, nowMs = start + 1_000L)
        assertEquals(TimerRender.Running(s.endMs, 25), running)
        assertTrue(running.startsChronometer)

        val done = TimerRenderPlan.pomodoro(locked = false, state = s, minutes = 50, nowMs = s.endMs)
        assertEquals(TimerRender.Done, done)
        assertFalse(done.startsChronometer)
    }

    @Test
    fun focusLockedIsAStaticSample() {
        val r = TimerRenderPlan.focusLocked()
        assertEquals("25:00", r.sampleTime)
        assertFalse(r.startsChronometer)
    }

    @Test
    fun sampleTimeLooksLikeTheTimerFace() {
        assertEquals("50:00", TimerRenderPlan.sampleTime(50))
        assertEquals("5:00", TimerRenderPlan.sampleTime(5))
        assertEquals("1:00:00", TimerRenderPlan.sampleTime(60))
        assertEquals("3:00:00", TimerRenderPlan.sampleTime(180))
        assertEquals("0:00", TimerRenderPlan.sampleTime(-3))
    }
}
