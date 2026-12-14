package com.creatorlens.app

import android.os.PowerManager
import com.creatorlens.app.camera.ThermalMapper
import com.creatorlens.app.camera.gl.CropMath
import com.creatorlens.app.camera.gl.CropTransform
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class CropAndThermalTest {

    @Test
    fun cropMathClampsPanInsideMasterBounds() {
        val rect = CropMath.computeRect(
            centerX = 0.0,
            centerY = 0.5,
            zoom = 1.0,
            sourceAspectRatio = 16.0 / 9.0,
            targetAspectRatio = 9.0 / 16.0,
        )
        assertEquals(0.0f, rect.minU, 0.001f)
        assertTrue(rect.spanU > 0.30f && rect.spanU < 0.34f)
        assertEquals(1.0f, rect.spanV, 0.001f)
    }

    @Test
    fun cropTransformSmoothsTowardTarget() {
        val transform = CropTransform()
        transform.setTarget(0.8, 0.5, 1.0, 9.0 / 16.0)
        val firstStep = transform.stepAndComputeRect(16.0 / 9.0, alpha = 0.25)
        assertTrue(firstStep.clampedCenterX > 0.5f && firstStep.clampedCenterX < 0.8f)
    }

    @Test
    fun thermalMapperMapsSeriousAndCriticalLevels() {
        assertEquals(
            ThermalLevel.NOMINAL,
            ThermalMapper.fromAndroidThermalStatus(PowerManager.THERMAL_STATUS_LIGHT),
        )
        assertEquals(
            ThermalLevel.SERIOUS,
            ThermalMapper.fromAndroidThermalStatus(PowerManager.THERMAL_STATUS_SEVERE),
        )
        assertEquals(
            ThermalLevel.CRITICAL,
            ThermalMapper.fromAndroidThermalStatus(PowerManager.THERMAL_STATUS_CRITICAL),
        )
    }
}
