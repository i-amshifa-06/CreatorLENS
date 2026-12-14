package com.creatorlens.app

import com.creatorlens.app.camera.gl.LutProgram
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class LutProgramTest {
    private fun makeConfig(
        lookId: String = "custom_lut",
        bake: Boolean = true,
        intensity: Double = 0.5,
        lutSize: Long = 17L,
    ): ColorLookConfig {
        val bytes = if (lutSize > 0L) {
            ByteArray((lutSize * lutSize * lutSize * 4).toInt()) { 128.toByte() }
        } else {
            null
        }
        return ColorLookConfig(
            lookId = lookId,
            exposure = 0.0,
            contrast = 0.0,
            saturation = 0.0,
            temperature = 0.0,
            tint = 0.0,
            highlights = 0.0,
            shadows = 0.0,
            whites = 0.0,
            blacks = 0.0,
            sharpness = 0.0,
            lutIntensity = intensity,
            splitPreviewPosition = 1.0,
            bakeIntoRecording = bake,
            lutSize = lutSize,
            lutRgbaBytes = bytes,
        )
    }

    @Test
    fun `updateLook updates bake flag, intensity, and rejects changes while recording is locked`() {
        val lutProgram = LutProgram()
        val cfg = makeConfig(lookId = "custom_lut", bake = true, intensity = 0.5, lutSize = 17L)

        lutProgram.updateLook(cfg)
        assertTrue(lutProgram.activeLook.bakeIntoRecording)
        assertEquals(0.5, lutProgram.activeLook.lutIntensity, 1e-6)
        assertEquals(17L, lutProgram.activeLook.lutSize)

        lutProgram.setRecordingLocked(true)
        assertTrue(lutProgram.isRecordingLocked())

        assertThrows(IllegalStateException::class.java) {
            lutProgram.updateLook(makeConfig(lookId = "natural", bake = false, lutSize = 0L))
        }
        // Previous active recording LUT remains untouched
        assertEquals("custom_lut", lutProgram.activeLook.lookId)
        assertTrue(lutProgram.activeLook.bakeIntoRecording)

        lutProgram.setRecordingLocked(false)
        assertFalse(lutProgram.isRecordingLocked())
        lutProgram.updateLook(makeConfig(lookId = "natural", bake = false, lutSize = 0L))
        assertEquals("natural", lutProgram.activeLook.lookId)
        assertFalse(lutProgram.activeLook.bakeIntoRecording)
    }

    @Test
    fun `release unlocks recording and preserves pending LUT reload flag`() {
        val lutProgram = LutProgram()
        lutProgram.updateLook(makeConfig(lookId = "custom_lut", bake = true, lutSize = 17L))
        lutProgram.setRecordingLocked(true)

        lutProgram.release()
        assertFalse(lutProgram.isRecordingLocked())
        // Active look config remains intact for re-upload on next GL frame
        assertEquals(17L, lutProgram.activeLook.lutSize)
        assertTrue(lutProgram.activeLook.bakeIntoRecording)
    }
}
