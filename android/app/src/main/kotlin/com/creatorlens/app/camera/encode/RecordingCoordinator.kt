package com.creatorlens.app.camera.encode

import android.content.Context
import android.media.MediaFormat
import com.creatorlens.app.CameraEvent
import com.creatorlens.app.CameraEventFlutterApi
import com.creatorlens.app.CameraEventType
import com.creatorlens.app.CropWindowConfig
import com.creatorlens.app.DryRunResult
import com.creatorlens.app.DualRecordingTier
import com.creatorlens.app.RecordedFileOutput
import com.creatorlens.app.RecordingConfig
import com.creatorlens.app.RecordingOutputMode
import com.creatorlens.app.RecordingSessionResult
import com.creatorlens.app.ThermalLevel
import com.creatorlens.app.VideoCodecType
import com.creatorlens.app.camera.StorageMonitor
import com.creatorlens.app.camera.ThermalMonitor
import com.creatorlens.app.camera.gl.GlRenderer
import com.creatorlens.app.gallery.MediaStoreSaver
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Coordinates single-format and dual-format recording (Tiers A-D), live crop
 * keyframe capture, 2-second dry-run capability verification, storage watchdog,
 * and thermal protection.
 */
class RecordingCoordinator(
    private val context: Context,
    private val glRenderer: GlRenderer,
    private val storageMonitor: StorageMonitor,
    private val thermalMonitor: ThermalMonitor,
    private val eventApi: CameraEventFlutterApi,
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val active = AtomicBoolean(false)
    private val cropLock = Any()

    private var activeConfig: RecordingConfig? = null
    private var primaryFile: File? = null
    private var secondaryFile: File? = null
    private var primaryMuxer: MuxerSink? = null
    private var secondaryMuxer: MuxerSink? = null
    private var primaryVideoEncoder: VideoEncoder? = null
    private var secondaryVideoEncoder: VideoEncoder? = null
    private var audioEncoder: AudioEncoder? = null
    private var storageMonitorJob: Job? = null
    private var recordingEpochNs: Long = 0L

    private val cropKeyframes = mutableListOf<CropKeyframeEntry>()

    private data class CropKeyframeEntry(
        val timestampMs: Long,
        val centerX: Double,
        val centerY: Double,
        val zoom: Double,
        val targetAspectRatio: Double,
    )

    fun isRecording(): Boolean = active.get()

    fun pauseRecording() {
        if (!active.get()) return
        glRenderer.setEncoderPaused(true)
        audioEncoder?.setPaused(true)
        emitEvent(
            CameraEvent(
                type = CameraEventType.RECORDING_PAUSED,
                message = "Recording paused",
                sessionId = activeConfig?.sessionId,
            ),
        )
    }

    fun resumeRecording() {
        if (!active.get()) return
        audioEncoder?.setPaused(false)
        glRenderer.setEncoderPaused(false)
        emitEvent(
            CameraEvent(
                type = CameraEventType.RECORDING_RESUMED,
                message = "Recording resumed",
                sessionId = activeConfig?.sessionId,
            ),
        )
    }

    fun updateLiveCrop(crop: CropWindowConfig) {
        glRenderer.updateCropTarget(
            centerX = crop.centerX,
            centerY = crop.centerY,
            zoom = crop.zoom,
            targetAspectRatio = crop.targetAspectRatio,
            isLandscapeTarget = crop.isLandscapeTarget,
        )
        if (active.get() && !crop.isLandscapeTarget) {
            val tsMs = ((System.nanoTime() - recordingEpochNs) / 1_000_000L).coerceAtLeast(0L)
            synchronized(cropLock) {
                cropKeyframes.add(
                    CropKeyframeEntry(
                        timestampMs = tsMs,
                        centerX = crop.centerX,
                        centerY = crop.centerY,
                        zoom = crop.zoom,
                        targetAspectRatio = crop.targetAspectRatio,
                    ),
                )
            }
        }
    }

    fun handleThermalLevelChanged(level: ThermalLevel) {
        if (!active.get()) return
        if (level == ThermalLevel.SERIOUS) {
            emitEvent(
                CameraEvent(
                    type = CameraEventType.THERMAL_CHANGED,
                    message = "Device temperature serious: consider dropping dual tier.",
                    sessionId = activeConfig?.sessionId,
                    thermalLevel = level,
                ),
            )
        } else if (level == ThermalLevel.CRITICAL) {
            emitEvent(
                CameraEvent(
                    type = CameraEventType.THERMAL_CHANGED,
                    message = "Device temperature critical: stopping and finalizing files safely.",
                    sessionId = activeConfig?.sessionId,
                    thermalLevel = level,
                ),
            )
            scope.launch {
                try {
                    stopRecording()
                } catch (_: Throwable) {
                }
            }
        }
    }

    /**
     * Executes an automatic ~2-second dual-encoder dry run to verify whether the
     * active device can sustain Tier A (4K + 1080x1920) or Tier B (1080p + 608x1080)
     * concurrently before enabling live dual capture.
     */
    suspend fun runDualDryRun(codec: VideoCodecType): DryRunResult {
        if (active.get()) {
            throw IllegalStateException("Cannot run dry-run while recording is active")
        }
        val notes = mutableListOf<String>()
        val mime = if (codec == VideoCodecType.HEVC) {
            MediaFormat.MIMETYPE_VIDEO_HEVC
        } else {
            MediaFormat.MIMETYPE_VIDEO_AVC
        }

        // 1. Probe Tier A (4K + 1080x1920 @ 30fps)
        val tierA30 = testDualEncodersForTwoSeconds(
            primaryW = 3840,
            primaryH = 2160,
            secondaryW = 1080,
            secondaryH = 1920,
            fps = 30,
            bitratePrimary = 28_000_000,
            bitrateSecondary = 10_000_000,
            mime = mime,
            notes = notes,
            label = "Tier A (30fps)",
        )
        if (tierA30) {
            val tierA60 = testDualEncodersForTwoSeconds(
                primaryW = 3840,
                primaryH = 2160,
                secondaryW = 1080,
                secondaryH = 1920,
                fps = 60,
                bitratePrimary = 40_000_000,
                bitrateSecondary = 14_000_000,
                mime = mime,
                notes = notes,
                label = "Tier A (60fps)",
            )
            return DryRunResult(
                verifiedTier = DualRecordingTier.TIER_A,
                tier60FpsSupported = tierA60,
                reason = if (tierA60) {
                    "Dry run verified Tier A 4K + 1080x1920 at up to 60 fps."
                } else {
                    "Dry run verified Tier A 4K + 1080x1920 at 30 fps (60 fps unstable)."
                },
                notes = notes,
            )
        }

        // 2. Probe Tier B (1080p + 608x1080 @ 30fps)
        val tierB30 = testDualEncodersForTwoSeconds(
            primaryW = 1920,
            primaryH = 1080,
            secondaryW = 608,
            secondaryH = 1080,
            fps = 30,
            bitratePrimary = 12_000_000,
            bitrateSecondary = 5_000_000,
            mime = mime,
            notes = notes,
            label = "Tier B (30fps)",
        )
        if (tierB30) {
            return DryRunResult(
                verifiedTier = DualRecordingTier.TIER_B,
                tier60FpsSupported = false,
                reason = "Dry run verified Tier B 1080p + native 608x1080 crop at 30 fps.",
                notes = notes,
            )
        }

        // 3. Fallback Tier C (single master + Media3 Transformer post-stop)
        val singleOk = testDualEncodersForTwoSeconds(
            primaryW = 1920,
            primaryH = 1080,
            secondaryW = 0,
            secondaryH = 0,
            fps = 30,
            bitratePrimary = 12_000_000,
            bitrateSecondary = 0,
            mime = mime,
            notes = notes,
            label = "Tier C single master",
        )
        return if (singleOk) {
            DryRunResult(
                verifiedTier = DualRecordingTier.TIER_C,
                tier60FpsSupported = false,
                reason = "Concurrent dual encoders unsupported; verified Tier C post-stop export.",
                notes = notes,
            )
        } else {
            DryRunResult(
                verifiedTier = DualRecordingTier.TIER_D,
                tier60FpsSupported = false,
                reason = "Hardware failed 1080p dry run; restricted to Tier D single format.",
                notes = notes,
            )
        }
    }

    private suspend fun testDualEncodersForTwoSeconds(
        primaryW: Int,
        primaryH: Int,
        secondaryW: Int,
        secondaryH: Int,
        fps: Int,
        bitratePrimary: Int,
        bitrateSecondary: Int,
        mime: String,
        notes: MutableList<String>,
        label: String,
    ): Boolean {
        val tempDir = File(context.cacheDir, "dryrun").apply { mkdirs() }
        val fileA = File(tempDir, "dry_a_${System.nanoTime()}.mp4")
        val fileB = if (secondaryW > 0) File(tempDir, "dry_b_${System.nanoTime()}.mp4") else null

        var muxA: MuxerSink? = null
        var muxB: MuxerSink? = null
        var encA: VideoEncoder? = null
        var encB: VideoEncoder? = null
        val firstFrameA = AtomicBoolean(false)
        val firstFrameB = AtomicBoolean(secondaryW <= 0)

        return try {
            muxA = MuxerSink(fileA, expectAudioTrack = false)
            encA = VideoEncoder(
                width = primaryW,
                height = primaryH,
                fps = fps,
                bitrateBps = bitratePrimary,
                mimeType = mime,
                muxerSink = muxA,
                onFirstFrameAccepted = { firstFrameA.set(true) },
                onError = {},
            )

            if (fileB != null) {
                muxB = MuxerSink(fileB, expectAudioTrack = false)
                encB = VideoEncoder(
                    width = secondaryW,
                    height = secondaryH,
                    fps = fps,
                    bitrateBps = bitrateSecondary,
                    mimeType = mime,
                    muxerSink = muxB,
                    onFirstFrameAccepted = { firstFrameB.set(true) },
                    onError = {},
                )
            }

            encA.start()
            encB?.start()
            glRenderer.updateCropTarget(0.5, 0.5, 1.0, 9.0 / 16.0, isLandscapeTarget = false, snapImmediately = true)
            glRenderer.updateCropTarget(0.5, 0.5, 1.0, 16.0 / 9.0, isLandscapeTarget = true, snapImmediately = true)
            glRenderer.attachEncoderSurfaces(
                primarySurface = encA.inputSurface,
                primaryWidth = primaryW,
                primaryHeight = primaryH,
                primaryUsesPortraitCrop = false,
                primaryAppliesCustomCrop = false,
                secondarySurface = encB?.inputSurface,
                secondaryWidth = secondaryW,
                secondaryHeight = secondaryH,
                sessionEpochNs = System.nanoTime(),
            )

            delay(1_800L)

            withContext(Dispatchers.IO) {
                glRenderer.detachEncoderSurfaces()
                encA.stop()
                encB?.stop()
                muxA.close()
                muxB?.close()
            }

            val okA = firstFrameA.get() && fileA.exists() && fileA.length() > 4096L
            val okB = fileB == null || (firstFrameB.get() && fileB.exists() && fileB.length() > 2048L)
            val passed = okA && okB
            android.util.Log.i(
                "CreatorLensRec",
                "DRY_RUN_$label passed=$passed okA=$okA sizeA=${fileA.length()} okB=$okB sizeB=${fileB?.length() ?: 0}",
            )
            notes.add("$label: ${if (passed) "PASS" else "FAIL (A=$okA, B=$okB)"}")
            passed
        } catch (t: Throwable) {
            android.util.Log.e("CreatorLensRec", "DRY_RUN_ERROR $label", t)
            notes.add("$label: FAIL (${t.javaClass.simpleName}: ${t.message})")
            false
        } finally {
            try {
                glRenderer.detachEncoderSurfaces()
            } catch (_: Throwable) {
            }
            try {
                encA?.stop()
            } catch (_: Throwable) {
            }
            try {
                encB?.stop()
            } catch (_: Throwable) {
            }
            try {
                muxA?.close()
            } catch (_: Throwable) {
            }
            try {
                muxB?.close()
            } catch (_: Throwable) {
            }
            fileA.delete()
            fileB?.delete()
        }
    }

    suspend fun startRecording(config: RecordingConfig): String {
        if (!active.compareAndSet(false, true)) {
            throw IllegalStateException("Recording already in progress")
        }

        val isDualLive = config.outputMode == RecordingOutputMode.DUAL &&
            (config.dualTier == DualRecordingTier.TIER_A || config.dualTier == DualRecordingTier.TIER_B) &&
            config.secondaryWidth > 0 && config.secondaryHeight > 0

        val totalBitrate = config.videoBitrateBps +
            (if (isDualLive) config.secondaryVideoBitrateBps else 0L) +
            (if (config.enableAudio) config.audioBitrateBps else 0L)

        val storage = storageMonitor.getStatus(totalBitrate)
        if (storage.isCriticalSpace) {
            active.set(false)
            throw IllegalStateException("Insufficient storage space to start recording")
        }

        activeConfig = config
        val dir = storageMonitor.recordingsDir()
        val filePrimary = File(dir, "creatorlens_${config.sessionId}_primary.mp4")
        val fileSecondary = if (isDualLive) File(dir, "creatorlens_${config.sessionId}_portrait.mp4") else null
        primaryFile = filePrimary
        secondaryFile = fileSecondary

        recordingEpochNs = System.nanoTime()
        synchronized(cropLock) {
            cropKeyframes.clear()
            cropKeyframes.add(
                CropKeyframeEntry(
                    timestampMs = 0L,
                    centerX = config.initialCrop.centerX,
                    centerY = config.initialCrop.centerY,
                    zoom = config.initialCrop.zoom,
                    targetAspectRatio = config.initialCrop.targetAspectRatio,
                ),
            )
        }
        glRenderer.updateCropTarget(
            centerX = config.initialCrop.centerX,
            centerY = config.initialCrop.centerY,
            zoom = config.initialCrop.zoom,
            targetAspectRatio = config.initialCrop.targetAspectRatio,
            isLandscapeTarget = false,
            snapImmediately = true,
        )
        val lCrop = config.landscapeInitialCrop
        glRenderer.updateCropTarget(
            centerX = lCrop?.centerX ?: 0.5,
            centerY = lCrop?.centerY ?: 0.5,
            zoom = lCrop?.zoom ?: 1.0,
            targetAspectRatio = lCrop?.targetAspectRatio ?: (16.0 / 9.0),
            isLandscapeTarget = true,
            snapImmediately = true,
        )

        emitEvent(
            CameraEvent(
                type = CameraEventType.RECORDING_STARTING,
                message = "Arming hardware encoders...",
                sessionId = config.sessionId,
            ),
        )

        val mime = when (config.codec) {
            VideoCodecType.HEVC -> MediaFormat.MIMETYPE_VIDEO_HEVC
            VideoCodecType.H264 -> MediaFormat.MIMETYPE_VIDEO_AVC
        }

        try {
            android.util.Log.i(
                "CreatorLensRec",
                "RECORDING_INIT session=${config.sessionId} mode=${config.outputMode} tier=${config.dualTier} primary=${config.width}x${config.height}@${config.fps} secondary=${config.secondaryWidth}x${config.secondaryHeight}",
            )
            val muxPrimary = MuxerSink(filePrimary, expectAudioTrack = config.enableAudio)
            primaryMuxer = muxPrimary
            val muxSecondary = if (isDualLive && fileSecondary != null) {
                MuxerSink(fileSecondary, expectAudioTrack = config.enableAudio)
            } else {
                null
            }
            secondaryMuxer = muxSecondary

            val primaryFirst = AtomicBoolean(false)
            val secondaryFirst = AtomicBoolean(!isDualLive)
            val startedEmitted = AtomicBoolean(false)

            fun maybeEmitStarted() {
                if (primaryFirst.get() && secondaryFirst.get() &&
                    startedEmitted.compareAndSet(false, true)
                ) {
                    android.util.Log.i("CreatorLensRec", "FIRST_FRAME_ACCEPTED session=${config.sessionId}")
                    emitEvent(
                        CameraEvent(
                            type = CameraEventType.RECORDING_STARTED,
                            message = "Encoder accepted first frame",
                            sessionId = config.sessionId,
                        ),
                    )
                }
            }

            val vPrimary = VideoEncoder(
                width = config.width.toInt(),
                height = config.height.toInt(),
                fps = config.fps.toInt(),
                bitrateBps = config.videoBitrateBps.toInt(),
                mimeType = mime,
                muxerSink = muxPrimary,
                onFirstFrameAccepted = {
                    primaryFirst.set(true)
                    maybeEmitStarted()
                },
                onError = { t ->
                    emitEvent(
                        CameraEvent(
                            type = CameraEventType.RECORDING_ERROR,
                            message = "Primary video encoder error: ${t.message}",
                            sessionId = config.sessionId,
                        ),
                    )
                },
            )
            primaryVideoEncoder = vPrimary

            val vSecondary = if (isDualLive && muxSecondary != null) {
                VideoEncoder(
                    width = config.secondaryWidth.toInt(),
                    height = config.secondaryHeight.toInt(),
                    fps = config.fps.toInt(),
                    bitrateBps = config.secondaryVideoBitrateBps.toInt(),
                    mimeType = mime,
                    muxerSink = muxSecondary,
                    onFirstFrameAccepted = {
                        secondaryFirst.set(true)
                        maybeEmitStarted()
                    },
                    onError = { t ->
                        emitEvent(
                            CameraEvent(
                                type = CameraEventType.RECORDING_ERROR,
                                message = "Secondary portrait encoder error: ${t.message}",
                                sessionId = config.sessionId,
                            ),
                        )
                    },
                )
            } else {
                null
            }
            secondaryVideoEncoder = vSecondary

            val sinkList = listOfNotNull(muxPrimary, muxSecondary)
            val aEnc = if (config.enableAudio) {
                AudioEncoder(
                    sampleRate = config.audioSampleRate.toInt(),
                    bitrateBps = config.audioBitrateBps.toInt(),
                    sessionEpochNs = recordingEpochNs,
                    muxerSinks = sinkList,
                    onAudioLevelDb = { db ->
                        emitEvent(
                            CameraEvent(
                                type = CameraEventType.AUDIO_LEVEL,
                                message = "audio_level",
                                sessionId = config.sessionId,
                                audioLevelDb = db,
                            ),
                        )
                    },
                    onError = { t ->
                        emitEvent(
                            CameraEvent(
                                type = CameraEventType.RECORDING_ERROR,
                                message = "Audio encoder error: ${t.message}",
                                sessionId = config.sessionId,
                            ),
                        )
                    },
                )
            } else {
                null
            }
            audioEncoder = aEnc

            vPrimary.start()
            vSecondary?.start()
            aEnc?.start()
            android.util.Log.i("CreatorLensRec", "ENCODERS_STARTED session=${config.sessionId}")

            val primaryUsesPortraitCrop = config.outputMode == RecordingOutputMode.PORTRAIT_ONLY
            val primaryAppliesCustomCrop = config.outputMode == RecordingOutputMode.SQUARE ||
                config.outputMode == RecordingOutputMode.CUSTOM_CROP

            glRenderer.attachEncoderSurfaces(
                primarySurface = vPrimary.inputSurface,
                primaryWidth = config.width.toInt(),
                primaryHeight = config.height.toInt(),
                primaryUsesPortraitCrop = primaryUsesPortraitCrop,
                primaryAppliesCustomCrop = primaryAppliesCustomCrop,
                secondarySurface = vSecondary?.inputSurface,
                secondaryWidth = config.secondaryWidth.toInt(),
                secondaryHeight = config.secondaryHeight.toInt(),
                sessionEpochNs = recordingEpochNs,
            )

            startStorageWatchdog(totalBitrate, config.sessionId)
            return config.sessionId
        } catch (t: Throwable) {
            android.util.Log.e("CreatorLensRec", "RECORDING_START_FAILED session=${config.sessionId}", t)
            cleanupFailedStart()
            throw t
        }
    }

    suspend fun stopRecording(): RecordingSessionResult {
        if (!active.compareAndSet(true, false)) {
            throw IllegalStateException("No active recording session")
        }

        storageMonitorJob?.cancel()
        storageMonitorJob = null

        val cfg = requireNotNull(activeConfig)
        val fileA = requireNotNull(primaryFile)
        val fileB = secondaryFile

        val result = withContext(Dispatchers.IO) {
            glRenderer.detachEncoderSurfaces()
            primaryVideoEncoder?.stop()
            secondaryVideoEncoder?.stop()
            audioEncoder?.stop()
            val primaryMeasuredFps = primaryVideoEncoder?.measuredFps()
            val secondaryMeasuredFps = secondaryVideoEncoder?.measuredFps()

            val durA = primaryMuxer?.durationMs() ?: 0L
            val durB = secondaryMuxer?.durationMs() ?: 0L
            primaryMuxer?.close()
            secondaryMuxer?.close()

            primaryVideoEncoder = null
            secondaryVideoEncoder = null
            audioEncoder = null
            primaryMuxer = null
            secondaryMuxer = null
            activeConfig = null
            primaryFile = null
            secondaryFile = null

            val cropJson = serializeAndSaveCropSidecar(cfg.sessionId)
            val outputs = mutableListOf<RecordedFileOutput>()
            var errorMsg: String? = null

            val primaryRole = when (cfg.outputMode) {
                RecordingOutputMode.DUAL,
                RecordingOutputMode.LANDSCAPE_ONLY -> "landscape"
                RecordingOutputMode.PORTRAIT_ONLY -> "portrait"
                RecordingOutputMode.SQUARE -> "square"
                RecordingOutputMode.CUSTOM_CROP -> "custom"
            }

            outputs.add(
                finalizeFileOutput(
                    role = primaryRole,
                    file = fileA,
                    width = cfg.width,
                    height = cfg.height,
                    durationMs = durA,
                    codec = cfg.codec,
                    saveToGallery = cfg.saveToGallery,
                    displayName = "CreatorLENS_${cfg.sessionId}_$primaryRole.mp4",
                    measuredFps = primaryMeasuredFps,
                    onGalleryError = { err -> errorMsg = err },
                ),
            )

            if (fileB != null && fileB.exists()) {
                outputs.add(
                    finalizeFileOutput(
                        role = "portrait",
                        file = fileB,
                        width = cfg.secondaryWidth,
                        height = cfg.secondaryHeight,
                        durationMs = durB,
                        codec = cfg.codec,
                        saveToGallery = cfg.saveToGallery,
                        displayName = "CreatorLENS_${cfg.sessionId}_portrait.mp4",
                        measuredFps = secondaryMeasuredFps,
                        onGalleryError = { err ->
                            errorMsg = listOfNotNull(errorMsg, err).joinToString(" | ")
                        },
                    ),
                )
            }

            val requiresPostExport = cfg.outputMode == RecordingOutputMode.DUAL &&
                cfg.dualTier == DualRecordingTier.TIER_C

            RecordingSessionResult(
                sessionId = cfg.sessionId,
                outputs = outputs,
                cropPathJson = cropJson,
                requiresPostExport = requiresPostExport,
                errorMessage = errorMsg,
            )
        }

        emitEvent(
            CameraEvent(
                type = CameraEventType.RECORDING_STOPPED,
                message = "Recording finalized",
                sessionId = result.sessionId,
                recordingResult = result,
            ),
        )
        return result
    }

    private fun finalizeFileOutput(
        role: String,
        file: File,
        width: Long,
        height: Long,
        durationMs: Long,
        codec: VideoCodecType,
        saveToGallery: Boolean,
        displayName: String,
        measuredFps: Double? = null,
        onGalleryError: (String) -> Unit,
    ): RecordedFileOutput {
        val size = if (file.exists()) file.length() else 0L
        var galleryUri: String? = null
        var saved = false
        if (saveToGallery && size > 0L) {
            try {
                galleryUri = MediaStoreSaver.saveVideoToGallery(
                    context = context,
                    sourceFile = file,
                    displayName = displayName,
                )
                saved = true
            } catch (t: Throwable) {
                onGalleryError("Saved app-private $role copy; gallery export failed: ${t.message}")
            }
        }
        return RecordedFileOutput(
            role = role,
            filePath = file.absolutePath,
            galleryUri = galleryUri,
            width = width,
            height = height,
            durationMs = durationMs,
            fileSizeBytes = size,
            codec = codec,
            savedToGallery = saved,
            measuredFps = measuredFps,
        )
    }

    private fun serializeAndSaveCropSidecar(sessionId: String): String {
        val snapshot = synchronized(cropLock) { cropKeyframes.toList() }
        val root = JSONObject()
        root.put("version", 1)
        val arr = JSONArray()
        for (kf in snapshot) {
            arr.put(
                JSONObject().apply {
                    put("timestampMs", kf.timestampMs)
                    put("centerX", kf.centerX)
                    put("centerY", kf.centerY)
                    put("zoom", kf.zoom)
                    put("targetAspectRatio", kf.targetAspectRatio)
                },
            )
        }
        root.put("keyframes", arr)
        val jsonStr = root.toString()
        try {
            File(storageMonitor.recordingsDir(), "${sessionId}_crop_path.json").writeText(jsonStr)
        } catch (_: Throwable) {
        }
        return jsonStr
    }

    private fun startStorageWatchdog(totalBitrateBps: Long, sessionId: String) {
        storageMonitorJob?.cancel()
        storageMonitorJob = scope.launch {
            while (isActive && active.get()) {
                delay(1_000L)
                val status = storageMonitor.getStatus(totalBitrateBps)
                if (status.isCriticalSpace && active.get()) {
                    emitEvent(
                        CameraEvent(
                            type = CameraEventType.STORAGE_WARNING,
                            message = "Storage critically low; finalizing files safely.",
                            sessionId = sessionId,
                            storageStatus = status,
                        ),
                    )
                    try {
                        stopRecording()
                    } catch (_: Throwable) {
                    }
                    break
                } else if (status.isLowSpace) {
                    emitEvent(
                        CameraEvent(
                            type = CameraEventType.STORAGE_WARNING,
                            message = "Low storage space remaining.",
                            sessionId = sessionId,
                            storageStatus = status,
                        ),
                    )
                }
            }
        }
    }

    private fun cleanupFailedStart() {
        storageMonitorJob?.cancel()
        storageMonitorJob = null
        glRenderer.detachEncoderSurfaces()
        try {
            primaryVideoEncoder?.stop()
        } catch (_: Throwable) {
        }
        try {
            secondaryVideoEncoder?.stop()
        } catch (_: Throwable) {
        }
        try {
            audioEncoder?.stop()
        } catch (_: Throwable) {
        }
        try {
            primaryMuxer?.close()
        } catch (_: Throwable) {
        }
        try {
            secondaryMuxer?.close()
        } catch (_: Throwable) {
        }
        try {
            primaryFile?.let { if (it.exists()) it.delete() }
        } catch (_: Throwable) {
        }
        try {
            secondaryFile?.let { if (it.exists()) it.delete() }
        } catch (_: Throwable) {
        }
        primaryVideoEncoder = null
        secondaryVideoEncoder = null
        audioEncoder = null
        primaryMuxer = null
        secondaryMuxer = null
        activeConfig = null
        primaryFile = null
        secondaryFile = null
        active.set(false)
    }

    private fun emitEvent(event: CameraEvent) {
        scope.launch {
            try {
                eventApi.onCameraEvent(event)
            } catch (_: Throwable) {
            }
        }
    }
}
