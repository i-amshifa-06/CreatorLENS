package com.creatorlens.app

import com.creatorlens.app.camera.FpsRangeSelector
import org.junit.Assert.assertEquals
import org.junit.Test

class FpsRangeSelectorTest {

    @Test
    fun prefersFixedRangeMatchThenNarrowestContainingRange() {
        val ranges = listOf(15 to 30, 24 to 30, 30 to 30, 24 to 60, 60 to 60)

        assertEquals(30 to 30, FpsRangeSelector.selectBestRange(ranges, 30))
        assertEquals(60 to 60, FpsRangeSelector.selectBestRange(ranges, 60))
        assertEquals(24 to 30, FpsRangeSelector.selectBestRange(ranges, 25))
    }

    @Test
    fun fallsBackToHighestUpperRangeWhenTargetExceedsMax() {
        val ranges = listOf(15 to 30, 24 to 30)
        assertEquals(15 to 30, FpsRangeSelector.selectBestRange(ranges, 60))
    }
}
