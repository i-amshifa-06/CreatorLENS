package com.creatorlens.app

import com.creatorlens.app.camera.CapabilityTierCalculator
import org.junit.Assert.assertEquals
import org.junit.Test

class CapabilityTierCalculatorTest {

    private fun sampleLens(width: Long, height: Long) = CameraLensInfo(
        id = "0",
        facing = LensFacing.BACK,
        lensType = LensType.WIDE,
        hardwareLevel = HardwareLevel.FULL,
        isLogicalMultiCam = false,
        physicalCameraIds = emptyList(),
        supportedVideoSizes = listOf(SizeDto(width, height)),
        supportedFpsRanges = listOf(FpsRangeDto(30, 30)),
        highSpeedFpsRanges = emptyList(),
        supportsManualExposure = true,
        isoRange = RangeIntDto(50, 3200),
        exposureTimeNsRange = RangeIntDto(100_000, 100_000_000),
        supportsManualFocus = true,
        minFocusDistanceDiopters = 10.0,
        supportsOis = true,
        supportsEis = true,
        supportsAppleLog = false,
        supportsHdr10Bit = false,
        zoomRange = RangeDoubleDto(1.0, 8.0),
        hasFlash = true,
        evRange = RangeDoubleDto(-2.0, 2.0),
    )

    private fun sampleEncoder(maxW: Long, maxH: Long, instances: Long) = VideoEncoderCapability(
        codecName = "c2.test.hevc",
        mimeType = "video/hevc",
        isHardwareAccelerated = true,
        maxWidth = maxW,
        maxHeight = maxH,
        maxFpsAt1080p = 60,
        maxFpsAt4k = 30,
        maxConcurrentInstances = instances,
    )

    @Test
    fun selectsTierAFor4kDualCapableHardware() {
        val (tier, _) = CapabilityTierCalculator.estimateDualTier(
            lenses = listOf(sampleLens(3840, 2160)),
            encoders = listOf(sampleEncoder(3840, 2160, 2)),
        )
        assertEquals(DualRecordingTier.TIER_A, tier)
    }

    @Test
    fun selectsTierBFor1080pDualCapableHardware() {
        val (tier, _) = CapabilityTierCalculator.estimateDualTier(
            lenses = listOf(sampleLens(1920, 1080)),
            encoders = listOf(sampleEncoder(1920, 1080, 2)),
        )
        assertEquals(DualRecordingTier.TIER_B, tier)
    }

    @Test
    fun selectsTierCForSingleInstanceEncoder() {
        val (tier, _) = CapabilityTierCalculator.estimateDualTier(
            lenses = listOf(sampleLens(3840, 2160)),
            encoders = listOf(sampleEncoder(3840, 2160, 1)),
        )
        assertEquals(DualRecordingTier.TIER_C, tier)
    }

    @Test
    fun selectsTierDWhenNoLensesExist() {
        val (tier, _) = CapabilityTierCalculator.estimateDualTier(
            lenses = emptyList(),
            encoders = listOf(sampleEncoder(1920, 1080, 1)),
        )
        assertEquals(DualRecordingTier.TIER_D, tier)
    }
}
