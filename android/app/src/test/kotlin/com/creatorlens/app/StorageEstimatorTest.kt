package com.creatorlens.app

import com.creatorlens.app.camera.StorageEstimator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class StorageEstimatorTest {

    @Test
    fun flagsLowAndCriticalThresholdsCorrectly() {
        val critical = StorageEstimator.computeStatus(
            availableBytes = 100L * 1024L * 1024L,
            totalBitrateBps = 12_000_000L,
        )
        assertTrue(critical.isCriticalSpace)
        assertTrue(critical.isLowSpace)
        assertEquals(0L, critical.estimatedRemainingSeconds)

        val low = StorageEstimator.computeStatus(
            availableBytes = 400L * 1024L * 1024L,
            totalBitrateBps = 12_000_000L,
        )
        assertFalse(low.isCriticalSpace)
        assertTrue(low.isLowSpace)
        assertTrue(low.estimatedRemainingSeconds > 0L)

        val healthy = StorageEstimator.computeStatus(
            availableBytes = 10L * 1024L * 1024L * 1024L,
            totalBitrateBps = 12_000_000L,
        )
        assertFalse(healthy.isCriticalSpace)
        assertFalse(healthy.isLowSpace)
    }
}
