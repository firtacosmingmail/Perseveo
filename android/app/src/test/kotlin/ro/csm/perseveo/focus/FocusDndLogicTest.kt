package ro.csm.perseveo.focus

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import ro.csm.perseveo.focus.FocusDndLogic.FILTER_ALARMS
import ro.csm.perseveo.focus.FocusDndLogic.FILTER_ALL
import ro.csm.perseveo.focus.FocusDndLogic.FILTER_NONE
import ro.csm.perseveo.focus.FocusDndLogic.FILTER_PRIORITY
import ro.csm.perseveo.focus.FocusDndLogic.FILTER_UNKNOWN

class FocusDndLogicTest {
    @Test
    fun `Android 15 and later use the automatic rule`() {
        assertFalse(FocusDndLogic.usesRule(34))
        assertTrue(FocusDndLogic.usesRule(35))
        assertTrue(FocusDndLogic.usesRule(36))
    }

    @Test
    fun `turns on only from all notifications, never over the user's DND`() {
        assertTrue(FocusDndLogic.mayTurnOn(FILTER_ALL))
        assertFalse(FocusDndLogic.mayTurnOn(FILTER_PRIORITY))
        assertFalse(FocusDndLogic.mayTurnOn(FILTER_NONE))
        assertFalse(FocusDndLogic.mayTurnOn(FILTER_ALARMS))
        assertFalse(FocusDndLogic.mayTurnOn(FILTER_UNKNOWN))
    }

    @Test
    fun `restores exactly the previous filter while ours is still set`() {
        assertEquals(FILTER_ALL, FocusDndLogic.restoreTo(FILTER_PRIORITY, FILTER_ALL))
        assertEquals(FILTER_ALARMS, FocusDndLogic.restoreTo(FILTER_PRIORITY, FILTER_ALARMS))
        assertEquals(FILTER_ALL, FocusDndLogic.restoreTo(FILTER_PRIORITY, null))
        assertEquals(FILTER_ALL, FocusDndLogic.restoreTo(FILTER_PRIORITY, FILTER_UNKNOWN))
    }

    @Test
    fun `leaves the filter alone when the user changed it meanwhile`() {
        assertNull(FocusDndLogic.restoreTo(FILTER_ALL, FILTER_ALL))
        assertNull(FocusDndLogic.restoreTo(FILTER_NONE, FILTER_ALL))
        assertNull(FocusDndLogic.restoreTo(FILTER_ALARMS, FILTER_ALL))
    }

    @Test
    fun `due at and after the planned end`() {
        assertFalse(FocusDndLogic.isDue(999, 1000))
        assertTrue(FocusDndLogic.isDue(1000, 1000))
        assertTrue(FocusDndLogic.isDue(1001, 1000))
    }

    @Test
    fun `until summary is zero padded`() {
        assertEquals("Until 09:05", FocusDndLogic.untilSummary(9, 5))
        assertEquals("Until 14:30", FocusDndLogic.untilSummary(14, 30))
    }
}
