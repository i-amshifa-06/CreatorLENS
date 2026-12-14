package com.creatorlens.app.camera

import android.graphics.Rect
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraMetadata
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.params.MeteringRectangle
import android.hardware.camera2.params.RggbChannelVector
import android.os.Build
import com.creatorlens.app.ManualControlsConfig
import com.creatorlens.app.StabilizationMode
import com.creatorlens.app.WhiteBalancePreset
import kotlin.math.roundToInt

/** Pure math helpers for Camera2 manual controls (JVM unit-testable). */
object ManualControlMath {
    fun evToCompensationIndex(ev: Double, step: Double, minIndex: Int, maxIndex: Int): Int {
        if (step <= 0.0) return 0
        return (ev / step).roundToInt().coerceIn(minIndex, maxIndex)
    }

    fun computeScalerCropRect(
        activeWidth: Int,
        activeHeight: Int,
        zoomRatio: Double,
    ): IntArray {
        val safeW = activeWidth.coerceAtLeast(2)
        val safeH = activeHeight.coerceAtLeast(2)
        val z = zoomRatio.coerceAtLeast(1.0)
        if (z <= 1.001) {
            return intArrayOf(0, 0, safeW, safeH)
        }
        val cropW = (safeW / z).roundToInt().coerceIn(2, safeW)
        val cropH = (safeH / z).roundToInt().coerceIn(2, safeH)
        val left = ((safeW - cropW) / 2).coerceAtLeast(0)
        val top = ((safeH - cropH) / 2).coerceAtLeast(0)
        return intArrayOf(left, top, left + cropW, top + cropH)
    }

    fun normalizedFocusToDiopters(normalized: Double, minFocusDiopters: Float): Float {
        // 0.0 => infinity (0 diopters), 1.0 => macro (minFocusDiopters)
        return (normalized.coerceIn(0.0, 1.0) * minFocusDiopters).toFloat()
    }

    /**
     * Approximates RGB channel gains for Camera2 COLOR_CORRECTION_MODE_TRANSFORM_MATRIX
     * across 2500K-8000K without requiring device-specific calibration tables.
     */
    fun kelvinToRggbGains(kelvin: Int): FloatArray {
        val k = kelvin.coerceIn(2500, 8000)
        val t = (k - 5250) / 2750f // -1 (warm 2500K) to +1 (cool 8000K)
        val rGain = (1.6f + t * 0.65f).coerceIn(1.0f, 3.0f)
        val bGain = (1.6f - t * 0.65f).coerceIn(1.0f, 3.0f)
        return floatArrayOf(rGain, 1.0f, 1.0f, bGain)
    }

    fun computeTapFocusRegion(
        normX: Double,
        normY: Double,
        activeWidth: Int,
        activeHeight: Int,
        isFrontFacing: Boolean,
    ): IntArray {
        val clampedX = (if (isFrontFacing) 1.0 - normX else normX).coerceIn(0.05, 0.95)
        val clampedY = normY.coerceIn(0.05, 0.95)
        val halfBoxW = (activeWidth * 0.08).roundToInt().coerceAtLeast(32)
        val halfBoxH = (activeHeight * 0.08).roundToInt().coerceAtLeast(32)
        val cx = (clampedX * activeWidth).roundToInt()
        val cy = (clampedY * activeHeight).roundToInt()
        val left = (cx - halfBoxW).coerceIn(0, (activeWidth - halfBoxW * 2).coerceAtLeast(0))
        val top = (cy - halfBoxH).coerceIn(0, (activeHeight - halfBoxH * 2).coerceAtLeast(0))
        val right = (left + halfBoxW * 2).coerceAtMost(activeWidth)
        val bottom = (top + halfBoxH * 2).coerceAtMost(activeHeight)
        return intArrayOf(left, top, right, bottom)
    }
}

object ManualControlsApplier {
    fun apply(
        builder: CaptureRequest.Builder,
        chars: CameraCharacteristics,
        controls: ManualControlsConfig,
        tapFocusRect: Rect? = null,
    ) {
        // Zoom: always reset crop region to full active array at 1.0x so HAL never retains leftover zoom.
        val activeArray = chars.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
        var usedZoomRatioApi = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val zoomRange = chars.get(CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE)
            if (zoomRange != null) {
                val z = controls.zoomRatio.toFloat().coerceIn(zoomRange.lower, zoomRange.upper)
                builder.set(CaptureRequest.CONTROL_ZOOM_RATIO, z)
                usedZoomRatioApi = true
                if (activeArray != null) {
                    builder.set(CaptureRequest.SCALER_CROP_REGION, activeArray)
                }
            }
        }
        if (!usedZoomRatioApi && activeArray != null) {
            val maxDigital = (chars.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM) ?: 1.0f).toDouble()
            val clampedZ = controls.zoomRatio.coerceIn(1.0, maxDigital.coerceAtLeast(1.0))
            val coords = ManualControlMath.computeScalerCropRect(
                activeWidth = activeArray.width(),
                activeHeight = activeArray.height(),
                zoomRatio = clampedZ,
            )
            builder.set(
                CaptureRequest.SCALER_CROP_REGION,
                Rect(
                    activeArray.left + coords[0],
                    activeArray.top + coords[1],
                    activeArray.left + coords[2],
                    activeArray.top + coords[3],
                ),
            )
        }

        // Torch (only if flash exists on this lens)
        val hasFlash = chars.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
        if (hasFlash && controls.torchEnabled) {
            builder.set(CaptureRequest.FLASH_MODE, CameraMetadata.FLASH_MODE_TORCH)
        } else {
            builder.set(CaptureRequest.FLASH_MODE, CameraMetadata.FLASH_MODE_OFF)
        }

        // Focus (AF / MF / AF Lock)
        val afModes = chars.get(CameraCharacteristics.CONTROL_AF_AVAILABLE_MODES) ?: IntArray(0)
        val minDiopters = chars.get(CameraCharacteristics.LENS_INFO_MINIMUM_FOCUS_DISTANCE) ?: 0f
        if (!controls.autoFocus && minDiopters > 0f && afModes.contains(CaptureRequest.CONTROL_AF_MODE_OFF)) {
            builder.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_OFF)
            builder.set(
                CaptureRequest.LENS_FOCUS_DISTANCE,
                ManualControlMath.normalizedFocusToDiopters(controls.focusDistanceNormalized, minDiopters),
            )
        } else {
            if (controls.afLock && afModes.contains(CaptureRequest.CONTROL_AF_MODE_AUTO)) {
                builder.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_AUTO)
            } else if (afModes.contains(CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO)) {
                builder.set(CaptureRequest.CONTROL_AF_MODE, CaptureRequest.CONTROL_AF_MODE_CONTINUOUS_VIDEO)
            }
            if (tapFocusRect != null) {
                val maxAfRegions = chars.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AF) ?: 0
                if (maxAfRegions > 0) {
                    builder.set(
                        CaptureRequest.CONTROL_AF_REGIONS,
                        arrayOf(MeteringRectangle(tapFocusRect, MeteringRectangle.METERING_WEIGHT_MAX)),
                    )
                }
            }
        }

        // Exposure (Auto + EV + AE Lock OR Manual ISO + Shutter)
        val caps = chars.get(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES) ?: IntArray(0)
        val supportsManualSensor =
            caps.contains(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES_MANUAL_SENSOR)
        val isoRange = chars.get(CameraCharacteristics.SENSOR_INFO_SENSITIVITY_RANGE)
        val expRange = chars.get(CameraCharacteristics.SENSOR_INFO_EXPOSURE_TIME_RANGE)

        if (!controls.autoExposure && supportsManualSensor && isoRange != null && expRange != null) {
            builder.set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_OFF)
            builder.set(
                CaptureRequest.SENSOR_SENSITIVITY,
                controls.iso.toInt().coerceIn(isoRange.lower, isoRange.upper),
            )
            builder.set(
                CaptureRequest.SENSOR_EXPOSURE_TIME,
                controls.shutterNs.coerceIn(expRange.lower, expRange.upper),
            )
        } else {
            builder.set(CaptureRequest.CONTROL_AE_MODE, CaptureRequest.CONTROL_AE_MODE_ON)
            builder.set(CaptureRequest.CONTROL_AE_LOCK, controls.aeLock)
            val compRange = chars.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_RANGE)
            val compStep = chars.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_STEP)
            if (compRange != null && compStep != null) {
                val idx = ManualControlMath.evToCompensationIndex(
                    ev = controls.evCompensation,
                    step = compStep.toDouble(),
                    minIndex = compRange.lower,
                    maxIndex = compRange.upper,
                )
                builder.set(CaptureRequest.CONTROL_AE_EXPOSURE_COMPENSATION, idx)
            }
            if (tapFocusRect != null) {
                val maxAeRegions = chars.get(CameraCharacteristics.CONTROL_MAX_REGIONS_AE) ?: 0
                if (maxAeRegions > 0) {
                    builder.set(
                        CaptureRequest.CONTROL_AE_REGIONS,
                        arrayOf(MeteringRectangle(tapFocusRect, MeteringRectangle.METERING_WEIGHT_MAX)),
                    )
                }
            }
        }

        // White Balance
        val awbModes = chars.get(CameraCharacteristics.CONTROL_AWB_AVAILABLE_MODES) ?: IntArray(0)
        when (controls.wbPreset) {
            WhiteBalancePreset.AUTO -> {
                builder.set(CaptureRequest.CONTROL_AWB_MODE, CaptureRequest.CONTROL_AWB_MODE_AUTO)
            }
            WhiteBalancePreset.DAYLIGHT -> {
                setAwbOrAuto(builder, awbModes, CaptureRequest.CONTROL_AWB_MODE_DAYLIGHT)
            }
            WhiteBalancePreset.CLOUDY -> {
                setAwbOrAuto(builder, awbModes, CaptureRequest.CONTROL_AWB_MODE_CLOUDY_DAYLIGHT)
            }
            WhiteBalancePreset.TUNGSTEN -> {
                setAwbOrAuto(builder, awbModes, CaptureRequest.CONTROL_AWB_MODE_INCANDESCENT)
            }
            WhiteBalancePreset.FLUORESCENT -> {
                setAwbOrAuto(builder, awbModes, CaptureRequest.CONTROL_AWB_MODE_FLUORESCENT)
            }
            WhiteBalancePreset.KELVIN -> {
                builder.set(CaptureRequest.CONTROL_AWB_MODE, CaptureRequest.CONTROL_AWB_MODE_OFF)
                builder.set(
                    CaptureRequest.COLOR_CORRECTION_MODE,
                    CaptureRequest.COLOR_CORRECTION_MODE_TRANSFORM_MATRIX,
                )
                val gains = ManualControlMath.kelvinToRggbGains(controls.wbKelvin.toInt())
                builder.set(
                    CaptureRequest.COLOR_CORRECTION_GAINS,
                    RggbChannelVector(gains[0], gains[1], gains[2], gains[3]),
                )
            }
        }

        // Stabilization (OIS / EIS)
        val oisModes = chars.get(CameraCharacteristics.LENS_INFO_AVAILABLE_OPTICAL_STABILIZATION) ?: IntArray(0)
        val eisModes = chars.get(CameraCharacteristics.CONTROL_AVAILABLE_VIDEO_STABILIZATION_MODES) ?: IntArray(0)
        when (controls.stabilization) {
            StabilizationMode.OFF -> {
                if (oisModes.contains(CameraMetadata.LENS_OPTICAL_STABILIZATION_MODE_OFF)) {
                    builder.set(CaptureRequest.LENS_OPTICAL_STABILIZATION_MODE, CameraMetadata.LENS_OPTICAL_STABILIZATION_MODE_OFF)
                }
                builder.set(CaptureRequest.CONTROL_VIDEO_STABILIZATION_MODE, CameraMetadata.CONTROL_VIDEO_STABILIZATION_MODE_OFF)
            }
            StabilizationMode.OIS -> {
                if (oisModes.contains(CameraMetadata.LENS_OPTICAL_STABILIZATION_MODE_ON)) {
                    builder.set(CaptureRequest.LENS_OPTICAL_STABILIZATION_MODE, CameraMetadata.LENS_OPTICAL_STABILIZATION_MODE_ON)
                }
                builder.set(CaptureRequest.CONTROL_VIDEO_STABILIZATION_MODE, CameraMetadata.CONTROL_VIDEO_STABILIZATION_MODE_OFF)
            }
            StabilizationMode.EIS -> {
                if (oisModes.contains(CameraMetadata.LENS_OPTICAL_STABILIZATION_MODE_OFF)) {
                    builder.set(CaptureRequest.LENS_OPTICAL_STABILIZATION_MODE, CameraMetadata.LENS_OPTICAL_STABILIZATION_MODE_OFF)
                }
                if (eisModes.contains(CameraMetadata.CONTROL_VIDEO_STABILIZATION_MODE_ON)) {
                    builder.set(CaptureRequest.CONTROL_VIDEO_STABILIZATION_MODE, CameraMetadata.CONTROL_VIDEO_STABILIZATION_MODE_ON)
                }
            }
        }
    }

    private fun setAwbOrAuto(builder: CaptureRequest.Builder, supported: IntArray, target: Int) {
        if (supported.contains(target)) {
            builder.set(CaptureRequest.CONTROL_AWB_MODE, target)
        } else {
            builder.set(CaptureRequest.CONTROL_AWB_MODE, CaptureRequest.CONTROL_AWB_MODE_AUTO)
        }
    }
}
