package com.creatorlens.app.camera

import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CameraMetadata
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.media.MediaRecorder
import android.os.Build
import com.creatorlens.app.AudioInputInfo
import com.creatorlens.app.AudioRouteType
import com.creatorlens.app.CameraLensInfo
import com.creatorlens.app.DeviceCapabilities
import com.creatorlens.app.DualRecordingTier
import com.creatorlens.app.FpsRangeDto
import com.creatorlens.app.HardwareLevel
import com.creatorlens.app.LensFacing
import com.creatorlens.app.LensType
import com.creatorlens.app.RangeDoubleDto
import com.creatorlens.app.RangeIntDto
import com.creatorlens.app.SizeDto
import com.creatorlens.app.VideoEncoderCapability

/** Pure logic extracted for JVM JUnit verification without Android framework mocks. */
object CapabilityTierCalculator {
    fun estimateDualTier(
        lenses: List<CameraLensInfo>,
        encoders: List<VideoEncoderCapability>,
    ): Pair<DualRecordingTier, String> {
        if (lenses.isEmpty()) {
            return DualRecordingTier.TIER_D to "No camera lenses reported by Camera2."
        }
        val hwEncoders = encoders.filter { it.isHardwareAccelerated }
        if (hwEncoders.isEmpty()) {
            return DualRecordingTier.TIER_C to "No hardware video encoders detected; post-stop export fallback."
        }
        val maxInstances = hwEncoders.maxOf { it.maxConcurrentInstances }
        val has4kCamera = lenses.any { lens ->
            lens.supportedVideoSizes.any { it.width >= 3840 && it.height >= 2160 }
        }
        val has1080pCamera = lenses.any { lens ->
            lens.supportedVideoSizes.any { it.width >= 1920 && it.height >= 1080 }
        }
        val has4kHwEncoder = hwEncoders.any { it.maxWidth >= 3840 && it.maxHeight >= 2160 }

        return when {
            maxInstances >= 2 && has4kCamera && has4kHwEncoder ->
                DualRecordingTier.TIER_A to "Hardware reports 4K camera + 4K encoder + >=2 instances."
            maxInstances >= 2 && has1080pCamera ->
                DualRecordingTier.TIER_B to "Hardware reports 1080p camera + >=2 encoder instances."
            has1080pCamera ->
                DualRecordingTier.TIER_C to "Single hardware encoder instance; post-stop second format."
            else ->
                DualRecordingTier.TIER_D to "Limited video resolutions; single format only."
        }
    }
}

class CapabilityProbe(private val context: Context) {

    fun probe(): DeviceCapabilities {
        val notes = mutableListOf<String>()
        val cameraManager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
        val lenses = probeLenses(cameraManager, notes)
        val encoders = probeEncoders(notes)
        val audioInputs = probeAudioInputs(notes)

        val supportsConcurrent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                cameraManager.concurrentCameraIds.isNotEmpty()
            } catch (t: Throwable) {
                notes.add("Concurrent camera query failed: ${t.message}")
                false
            }
        } else {
            false
        }

        val (tier, tierReason) = CapabilityTierCalculator.estimateDualTier(lenses, encoders)
        val appVersion = try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.getPackageInfo(
                    context.packageName,
                    PackageManager.PackageInfoFlags.of(0),
                )
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getPackageInfo(context.packageName, 0)
            }
            info.versionName ?: "1.0.0"
        } catch (_: Throwable) {
            "1.0.0"
        }

        return DeviceCapabilities(
            platform = "android",
            deviceModel = "${Build.MANUFACTURER} ${Build.MODEL}".trim(),
            osVersion = "Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})",
            appVersion = appVersion,
            lenses = lenses,
            videoEncoders = encoders,
            audioInputs = audioInputs,
            supportsConcurrentCameras = supportsConcurrent,
            supportsPauseResume = true,
            probedDualTier = tier,
            dualTierVerifiedByDryRun = false, // Phase 6 runs live 2s dry-run verification.
            dualTierReason = tierReason,
            probeNotes = notes,
            probedAtEpochMs = System.currentTimeMillis(),
        )
    }

    private fun probeLenses(
        cameraManager: CameraManager,
        notes: MutableList<String>,
    ): List<CameraLensInfo> {
        val ids = try {
            cameraManager.cameraIdList
        } catch (t: Throwable) {
            notes.add("Failed to list Camera2 IDs: ${t.message}")
            return emptyList()
        }

        return ids.mapNotNull { id ->
            try {
                val chars = cameraManager.getCameraCharacteristics(id)
                buildLensInfo(id, chars)
            } catch (t: Throwable) {
                notes.add("Skipped camera $id: ${t.message}")
                null
            }
        }
    }

    private fun buildLensInfo(id: String, chars: CameraCharacteristics): CameraLensInfo {
        val facing = when (chars.get(CameraCharacteristics.LENS_FACING)) {
            CameraCharacteristics.LENS_FACING_BACK -> LensFacing.BACK
            CameraCharacteristics.LENS_FACING_FRONT -> LensFacing.FRONT
            else -> LensFacing.EXTERNAL
        }

        val hwLevel = when (chars.get(CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL)) {
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_LEGACY -> HardwareLevel.LEGACY
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_LIMITED -> HardwareLevel.LIMITED
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_FULL -> HardwareLevel.FULL
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_3 -> HardwareLevel.LEVEL3
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_EXTERNAL -> HardwareLevel.EXTERNAL
            else -> HardwareLevel.UNKNOWN
        }

        val capabilities = chars.get(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES) ?: IntArray(0)
        val hasManualSensor = capabilities.contains(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES_MANUAL_SENSOR)
        val isLogicalMulti = capabilities.contains(CameraCharacteristics.REQUEST_AVAILABLE_CAPABILITIES_LOGICAL_MULTI_CAMERA)

        val physicalIds: List<String> = try {
            chars.physicalCameraIds.toList()
        } catch (_: Throwable) {
            emptyList()
        }

        val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
        val rawSizes = map?.getOutputSizes(MediaRecorder::class.java)
            ?: map?.getOutputSizes(android.graphics.SurfaceTexture::class.java)
            ?: emptyArray()
        val videoSizes = rawSizes
            .map { SizeDto(it.width.toLong(), it.height.toLong()) }
            .distinctBy { "${it.width}x${it.height}" }
            .sortedByDescending { it.width * it.height }

        val fpsRanges = (chars.get(CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES) ?: emptyArray())
            .map { FpsRangeDto(it.lower.toLong(), it.upper.toLong()) }
            .distinct()

        val highSpeedRanges = try {
            (map?.highSpeedVideoFpsRanges ?: emptyArray())
                .map { FpsRangeDto(it.lower.toLong(), it.upper.toLong()) }
                .distinct()
        } catch (_: Throwable) {
            emptyList()
        }

        val isoRange = chars.get(CameraCharacteristics.SENSOR_INFO_SENSITIVITY_RANGE)?.let {
            RangeIntDto(it.lower.toLong(), it.upper.toLong())
        }
        val exposureRange = chars.get(CameraCharacteristics.SENSOR_INFO_EXPOSURE_TIME_RANGE)?.let {
            RangeIntDto(it.lower, it.upper)
        }
        val minFocus = chars.get(CameraCharacteristics.LENS_INFO_MINIMUM_FOCUS_DISTANCE)?.toDouble()
        val supportsManualFocus = hasManualSensor && (minFocus != null && minFocus > 0.0)

        val oisModes = chars.get(CameraCharacteristics.LENS_INFO_AVAILABLE_OPTICAL_STABILIZATION) ?: IntArray(0)
        val supportsOis = oisModes.contains(CameraMetadata.LENS_OPTICAL_STABILIZATION_MODE_ON)

        val eisModes = chars.get(CameraCharacteristics.CONTROL_AVAILABLE_VIDEO_STABILIZATION_MODES) ?: IntArray(0)
        val supportsEis = eisModes.any { it != CameraMetadata.CONTROL_VIDEO_STABILIZATION_MODE_OFF }

        val supportsHdr10 = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            try {
                val profiles = chars.get(CameraCharacteristics.REQUEST_AVAILABLE_DYNAMIC_RANGE_PROFILES)
                (profiles?.supportedProfiles?.size ?: 0) > 1
            } catch (_: Throwable) {
                false
            }
        } else {
            false
        }

        val zoomRange = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            chars.get(CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE)?.let {
                RangeDoubleDto(it.lower.toDouble(), it.upper.toDouble())
            }
        } else {
            null
        } ?: RangeDoubleDto(
            1.0,
            (chars.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM) ?: 1.0f).toDouble(),
        )

        val focalLengths = chars.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
        val lensType = classifyLensType(focalLengths?.firstOrNull())
        val hasFlash = chars.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
        val evRange = run {
            val compRange = chars.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_RANGE)
            val compStep = chars.get(CameraCharacteristics.CONTROL_AE_COMPENSATION_STEP)
            if (compRange != null && compStep != null && compStep.toDouble() > 0.0) {
                val step = compStep.toDouble()
                RangeDoubleDto(compRange.lower * step, compRange.upper * step)
            } else {
                null
            }
        }

        return CameraLensInfo(
            id = id,
            facing = facing,
            lensType = lensType,
            hardwareLevel = hwLevel,
            isLogicalMultiCam = isLogicalMulti,
            physicalCameraIds = physicalIds,
            supportedVideoSizes = videoSizes,
            supportedFpsRanges = fpsRanges,
            highSpeedFpsRanges = highSpeedRanges,
            supportsManualExposure = hasManualSensor && isoRange != null && exposureRange != null,
            isoRange = isoRange,
            exposureTimeNsRange = exposureRange,
            supportsManualFocus = supportsManualFocus,
            minFocusDistanceDiopters = minFocus,
            supportsOis = supportsOis,
            supportsEis = supportsEis,
            supportsAppleLog = false,
            supportsHdr10Bit = supportsHdr10,
            zoomRange = zoomRange,
            hasFlash = hasFlash,
            evRange = evRange,
        )
    }

    private fun classifyLensType(focalMm: Float?): LensType {
        if (focalMm == null) return LensType.UNKNOWN
        return when {
            focalMm < 2.8f -> LensType.ULTRA_WIDE
            focalMm > 6.5f -> LensType.TELEPHOTO
            else -> LensType.WIDE
        }
    }

    private fun probeEncoders(notes: MutableList<String>): List<VideoEncoderCapability> {
        val result = mutableListOf<VideoEncoderCapability>()
        val targetMimes = setOf("video/avc", "video/hevc")
        try {
            val list = MediaCodecList(MediaCodecList.REGULAR_CODECS)
            for (info in list.codecInfos) {
                if (!info.isEncoder) continue
                for (mime in info.supportedTypes) {
                    if (mime.lowercase() !in targetMimes) continue
                    val caps = info.getCapabilitiesForType(mime) ?: continue
                    val videoCaps = caps.videoCapabilities ?: continue
                    val isHw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        info.isHardwareAccelerated
                    } else {
                        !info.name.startsWith("OMX.google.", ignoreCase = true)
                    }

                    val maxW = videoCaps.supportedWidths.upper
                    val maxH = videoCaps.supportedHeights.upper
                    val fps1080 = maxFrameRateOrZero(videoCaps, 1920, 1080)
                    val fps4k = maxFrameRateOrZero(videoCaps, 3840, 2160)
                    val maxInstances = caps.maxSupportedInstances.coerceAtLeast(1)

                    result.add(
                        VideoEncoderCapability(
                            codecName = info.name,
                            mimeType = mime.lowercase(),
                            isHardwareAccelerated = isHw,
                            maxWidth = maxW.toLong(),
                            maxHeight = maxH.toLong(),
                            maxFpsAt1080p = fps1080.toLong(),
                            maxFpsAt4k = fps4k.toLong(),
                            maxConcurrentInstances = maxInstances.toLong(),
                        ),
                    )
                }
            }
        } catch (t: Throwable) {
            notes.add("Encoder probe failed: ${t.message}")
        }
        return result
    }

    private fun maxFrameRateOrZero(
        caps: MediaCodecInfo.VideoCapabilities,
        width: Int,
        height: Int,
    ): Int {
        return try {
            if (!caps.isSizeSupported(width, height)) 0
            else caps.getSupportedFrameRatesFor(width, height).upper.toInt()
        } catch (_: Throwable) {
            0
        }
    }

    private fun probeAudioInputs(notes: MutableList<String>): List<AudioInputInfo> {
        return try {
            val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val devices = audioManager.getDevices(AudioManager.GET_DEVICES_INPUTS)
            devices.map { dev ->
                val route = when (dev.type) {
                    AudioDeviceInfo.TYPE_BUILTIN_MIC -> AudioRouteType.BUILT_IN
                    AudioDeviceInfo.TYPE_WIRED_HEADSET,
                    AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> AudioRouteType.WIRED
                    AudioDeviceInfo.TYPE_USB_DEVICE,
                    AudioDeviceInfo.TYPE_USB_ACCESSORY,
                    AudioDeviceInfo.TYPE_USB_HEADSET -> AudioRouteType.USB
                    AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
                    AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                    AudioDeviceInfo.TYPE_BLE_HEADSET -> AudioRouteType.BLUETOOTH
                    else -> AudioRouteType.UNKNOWN
                }
                val isCallBt = dev.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO
                val maxCh = (dev.channelCounts.maxOrNull() ?: 1).toLong()
                val rates = dev.sampleRates.map { it.toLong() }.ifEmpty { listOf(48000L) }
                AudioInputInfo(
                    id = dev.id.toString(),
                    name = dev.productName?.toString()?.ifBlank { route.name } ?: route.name,
                    routeType = route,
                    isLowQualityCallAudio = isCallBt,
                    maxChannelCount = maxCh,
                    supportedSampleRates = rates,
                )
            }
        } catch (t: Throwable) {
            notes.add("Audio input probe failed: ${t.message}")
            emptyList()
        }
    }
}
