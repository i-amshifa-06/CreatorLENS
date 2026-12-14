package com.creatorlens.app

import com.creatorlens.app.camera.ManualControlMath
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ManualControlMathTest {

    @Test
    fun evAndFocusConversionsClampCorrectly() {
        assertEquals(6, ManualControlMath.evToCompensationIndex(2.0, 1.0 / 3.0, -12, 12))
        assertEquals(-12, ManualControlMath.evToCompensationIndex(-9.0, 0.5, -12, 12))
        assertEquals(5.0f, ManualControlMath.normalizedFocusToDiopters(0.5, 10.0f), 0.001f)
        assertEquals(0.0f, ManualControlMath.normalizedFocusToDiopters(-1.0, 10.0f), 0.001f)
    }

    @Test
    fun kelvinRggbGainsShiftRedAndBlueAcrossTemperatureRange() {
        val warm = ManualControlMath.kelvinToRggbGains(2500)
        val cool = ManualControlMath.kelvinToRggbGains(8000)
        assertTrue(cool[0] > warm[0])
        assertTrue(warm[3] > cool[3])
    }

    @Test
    fun tapFocusRegionStaysInsideActiveArrayBounds() {
        val rect = ManualControlMath.computeTapFocusRegion(
            normX = 0.0,
            normY = 1.0,
            activeWidth = 4000,
            activeHeight = 3000,
            isFrontFacing = false,
        )
        assertTrue(rect[0] >= 0 && rect[1] >= 0)
        assertTrue(rect[2] <= 4000 && rect[3] <= 3000)
        assertTrue(rect[2] > rect[0] && rect[3] > rect[1])
    }

    @Test
    fun scalerCropResetAndZoomKeepValidCenteredBounds() {
        val full = ManualControlMath.computeScalerCropRect(4000, 3000, 1.0)
        assertEquals(0, full[0])
        assertEquals(0, full[1])
        assertEquals(4000, full[2])
        assertEquals(3000, full[3])

        val twoX = ManualControlMath.computeScalerCropRect(4000, 3000, 2.0)
        assertEquals(1000, twoX[0])
        assertEquals(750, twoX[1])
        assertEquals(3000, twoX[2])
        assertEquals(2250, twoX[3])
    }
}
