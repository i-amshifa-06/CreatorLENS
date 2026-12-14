package com.creatorlens.app.camera

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Rect
import android.graphics.SurfaceTexture
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.params.OutputConfiguration
import android.hardware.camera2.params.SessionConfiguration
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import android.util.Range
import android.util.Size
import android.view.Surface
import android.view.WindowManager
import com.creatorlens.app.CameraEvent
import com.creatorlens.app.CameraEventFlutterApi
import com.creatorlens.app.CameraEventType
import com.creatorlens.app.ManualControlsConfig
import com.creatorlens.app.PreviewSessionInfo
import com.creatorlens.app.StabilizationMode
import com.creatorlens.app.WhiteBalancePreset
import com.creatorlens.app.camera.gl.GlRenderer
import io.flutter.view.TextureRegistry
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.math.atan2

/** Pure FPS range selector tested on JVM without Android framework mocks. */
object FpsRangeSelector {
    fun selectBestRange(ranges: List<Pair<Int, Int>>, targetFps: Int): Pair<Int, Int>? {
        if (ranges.isEmpty()) return null
        ranges.firstOrNull { it.first == targetFps && it.second == targetFps }?.let { return it }
        val exactUpper = ranges.filter { it.first <= targetFps && it.second == targetFps }
        if (exactUpper.isNotEmpty()) {
            return exactUpper.minByOrNull { it.second - it.first }
        }
        val containing = ranges.filter { it.first <= targetFps && it.second >= targetFps }
        if (containing.isNotEmpty()) {
            return containing.minByOrNull { it.second - it.first }
        }
        return ranges.maxByOrNull { it.second }
    }
}

class CameraSessionController(
    private val context: Context,
    private val textureRegistry: TextureRegistry,
    private val eventApi: CameraEventFlutterApi,
) : SensorEventListener {
    private val cameraManager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val displayManager = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    val glRenderer = GlRenderer()

    private var cameraThread: HandlerThread? = null
    private var cameraHandler: Handler? = null
    private var portraitTextureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var landscapeTextureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var displayListener: DisplayManager.DisplayListener? = null
    private var cameraDevice: CameraDevice? = null
    private var captureSession: CameraCaptureSession? = null
    private var cameraInputSurface: Surface? = null
    private var currentCameraId: String? = null
    private var currentChars: CameraCharacteristics? = null
    private var currentIsFrontFacing: Boolean = false
    private var targetFps: Int = 30
    private var lastTapFocusRect: Rect? = null
    private var lastLevelEmitNs: Long = 0L

    private var manualControls = ManualControlsConfig(
        zoomRatio = 1.0,
        autoFocus = true,
        focusDistanceNormalized = 0.0,
        afLock = false,
        aeLock = false,
        evCompensation = 0.0,
        autoExposure = true,
        iso = 200L,
        shutterNs = 16_666_667L,
        wbPreset = WhiteBalancePreset.AUTO,
        wbKelvin = 5500L,
        stabilization = StabilizationMode.OFF,
        torchEnabled = false,
        mirrorFrontPreview = false,
        focusPeakingEnabled = false,
        zebrasEnabled = false,
        zebraThreshold = 0.92,
        histogramEnabled = false,
    )

    @SuppressLint("MissingPermission")
    suspend fun startPreview(requestedCameraId: String?): PreviewSessionInfo {
        stopPreview()

        val cameraId = selectCameraId(requestedCameraId)
        val chars = cameraManager.getCameraCharacteristics(cameraId)
        currentChars = chars
        val sensorOrientation = chars.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90
        val facing = chars.get(CameraCharacteristics.LENS_FACING)
        val isFront = facing == CameraCharacteristics.LENS_FACING_FRONT
        currentIsFrontFacing = isFront

        val previewSize = choosePreviewSize(chars)
        val portraitEntry = textureRegistry.createSurfaceTexture()
        val landscapeEntry = textureRegistry.createSurfaceTexture()
        portraitTextureEntry = portraitEntry
        landscapeTextureEntry = landscapeEntry
        val portraitPrevW = 540
        val portraitPrevH = 960
        val landscapePrevW = 960
        val landscapePrevH = 540
        val initialDispRot = currentDisplayRotationDegrees()
        Log.i(
            TAG,
            "FLUTTER_TEXTURE_REGISTERED portraitId=${portraitEntry.id()} (${portraitPrevW}x$portraitPrevH) " +
                "landscapeId=${landscapeEntry.id()} (${landscapePrevW}x$landscapePrevH) camStream=${previewSize.width}x${previewSize.height} " +
                "sensorOri=$sensorOrientation dispRot=$initialDispRot isFront=$isFront",
        )

        val cameraSurfaceTex = glRenderer.initialize(
            portraitPreviewSurfaceTexture = portraitEntry.surfaceTexture(),
            portraitPreviewWidth = portraitPrevW,
            portraitPreviewHeight = portraitPrevH,
            landscapePreviewSurfaceTexture = landscapeEntry.surfaceTexture(),
            landscapePreviewWidth = landscapePrevW,
            landscapePreviewHeight = landscapePrevH,
            cameraWidth = previewSize.width,
            cameraHeight = previewSize.height,
            sensorOrientationDeg = sensorOrientation,
            isFrontFacing = isFront,
            initialDisplayRotationDeg = initialDispRot,
        )
        registerDisplayRotationListener()
        syncGlOverlays()
        val inputSurface = Surface(cameraSurfaceTex)
        cameraInputSurface = inputSurface

        val thread = HandlerThread("CreatorLensCamera").apply { start() }
        cameraThread = thread
        val handler = Handler(thread.looper)
        cameraHandler = handler

        Log.i(TAG, "CAMERA_OPEN_REQUESTED cameraId=$cameraId")
        val device = openCamera(cameraId, handler)
        cameraDevice = device
        currentCameraId = cameraId

        val session = createCaptureSession(device, inputSurface, handler)
        captureSession = session

        applyRepeatingPreviewRequest(device, session, inputSurface, chars, handler)
        Log.i(TAG, "CAPTURE_REQUEST_SUBMITTED cameraId=$cameraId targetFps=$targetFps")

        val rendered = withContext(Dispatchers.IO) {
            glRenderer.awaitFirstFrameRendered(3000L)
        }
        if (!rendered) {
            val detail = glRenderer.lastRenderError ?: "Timed out waiting for first rendered preview frame"
            Log.e(TAG, "PREVIEW_START_FAILED cameraId=$cameraId reason=$detail")
            stopPreview()
            throw IllegalStateException("Camera preview failed to render frames: $detail")
        }

        registerHorizonSensor()
        emitEvent(CameraEvent(CameraEventType.PREVIEW_STARTED, "Preview started on camera $cameraId", cameraId))

        return PreviewSessionInfo(
            textureId = portraitEntry.id(),
            cameraId = cameraId,
            previewWidth = previewSize.width.toLong(),
            previewHeight = previewSize.height.toLong(),
            sensorOrientationDegrees = sensorOrientation.toLong(),
            isFrontFacing = isFront,
            portraitTextureId = portraitEntry.id(),
            portraitPreviewWidth = portraitPrevW.toLong(),
            portraitPreviewHeight = portraitPrevH.toLong(),
            landscapeTextureId = landscapeEntry.id(),
            landscapePreviewWidth = landscapePrevW.toLong(),
            landscapePreviewHeight = landscapePrevH.toLong(),
            sourceAspectRatio = glRenderer.lastSourceAspectRatio,
        )
    }

    suspend fun switchCamera(cameraId: String): PreviewSessionInfo {
        lastTapFocusRect = null
        return startPreview(cameraId)
    }

    suspend fun ensurePreviewRunning(cameraId: String) {
        if (cameraDevice != null && currentCameraId == cameraId) return
        startPreview(cameraId)
    }

    fun setTargetFps(fps: Int) {
        targetFps = fps
        reapplyRepeatingRequest()
    }

    fun applyManualControls(controls: ManualControlsConfig) {
        manualControls = controls
        syncGlOverlays()
        reapplyRepeatingRequest()
    }

    fun triggerTapToFocus(normX: Double, normY: Double) {
        val chars = currentChars ?: return
        val activeRect = chars.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE) ?: return
        val coords = ManualControlMath.computeTapFocusRegion(
            normX = normX,
            normY = normY,
            activeWidth = activeRect.width(),
            activeHeight = activeRect.height(),
            isFrontFacing = currentIsFrontFacing,
        )
        lastTapFocusRect = Rect(
            activeRect.left + coords[0],
            activeRect.top + coords[1],
            activeRect.left + coords[2],
            activeRect.top + coords[3],
        )
        reapplyRepeatingRequest(triggerAfPrecapture = true)
    }

    private fun syncGlOverlays() {
        glRenderer.setPreviewOverlays(
            mirrorHorizontal = currentIsFrontFacing && manualControls.mirrorFrontPreview,
            focusPeaking = manualControls.focusPeakingEnabled,
            zebras = manualControls.zebrasEnabled,
            zebraThreshold = manualControls.zebraThreshold.toFloat(),
            histogram = manualControls.histogramEnabled,
            onHistogram = { bins ->
                emitEvent(
                    CameraEvent(
                        type = CameraEventType.HISTOGRAM_DATA,
                        message = "histogram",
                        histogramBins = bins,
                    ),
                )
            },
        )
    }

    private fun reapplyRepeatingRequest(triggerAfPrecapture: Boolean = false) {
        val device = cameraDevice ?: return
        val session = captureSession ?: return
        val surface = cameraInputSurface ?: return
        val chars = currentChars ?: return
        val handler = cameraHandler ?: return
        applyRepeatingPreviewRequest(device, session, surface, chars, handler, triggerAfPrecapture)
    }

    private fun applyRepeatingPreviewRequest(
        device: CameraDevice,
        session: CameraCaptureSession,
        surface: Surface,
        chars: CameraCharacteristics,
        handler: Handler,
        triggerAf: Boolean = false,
    ) {
        val builder = device.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
            addTarget(surface)
            val ranges = (chars.get(CameraCharacteristics.CONTROL_AE_AVAILABLE_TARGET_FPS_RANGES)
                ?: emptyArray()).map { it.lower to it.upper }
            FpsRangeSelector.selectBestRange(ranges, targetFps)?.let { best ->
                set(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, Range(best.first, best.second))
            }
            ManualControlsApplier.apply(this, chars, manualControls, lastTapFocusRect)
        }

        session.setRepeatingRequest(builder.build(), null, handler)
        if (triggerAf && manualControls.autoFocus) {
            val triggerBuilder = device.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW).apply {
                addTarget(surface)
                ManualControlsApplier.apply(this, chars, manualControls, lastTapFocusRect)
                set(CaptureRequest.CONTROL_AF_TRIGGER, CaptureRequest.CONTROL_AF_TRIGGER_START)
            }
            try {
                session.capture(triggerBuilder.build(), null, handler)
            } catch (_: Throwable) {
            }
        }
    }

    fun stopPreview() {
        val prevId = currentCameraId
        unregisterHorizonSensor()
        unregisterDisplayRotationListener()
        try {
            captureSession?.close()
        } catch (_: Throwable) {
        }
        captureSession = null

        try {
            cameraDevice?.close()
        } catch (_: Throwable) {
        }
        cameraDevice = null
        currentCameraId = null
        currentChars = null

        cameraInputSurface?.release()
        cameraInputSurface = null

        glRenderer.release()

        portraitTextureEntry?.release()
        portraitTextureEntry = null
        landscapeTextureEntry?.release()
        landscapeTextureEntry = null

        cameraThread?.quitSafely()
        cameraThread = null
        cameraHandler = null

        if (prevId != null) {
            emitEvent(CameraEvent(CameraEventType.PREVIEW_STOPPED, "Preview stopped", prevId))
        }
    }

    private fun registerHorizonSensor() {
        val sensor = sensorManager.getDefaultSensor(Sensor.TYPE_GRAVITY)
            ?: sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            ?: return
        sensorManager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    private fun unregisterHorizonSensor() {
        sensorManager.unregisterListener(this)
    }

    override fun onSensorChanged(event: SensorEvent?) {
        event ?: return
        val nowNs = System.nanoTime()
        if (nowNs - lastLevelEmitNs < 80_000_000L) return
        lastLevelEmitNs = nowNs

        val gx = event.values[0].toDouble()
        val gy = event.values[1].toDouble()
        val angleDeg = Math.toDegrees(atan2(gx, gy))
        emitEvent(
            CameraEvent(
                type = CameraEventType.LEVEL_ANGLE,
                message = "level",
                levelDegrees = angleDeg,
            ),
        )
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    private fun selectCameraId(requestedId: String?): String {
        val ids = cameraManager.cameraIdList
        if (ids.isEmpty()) {
            throw IllegalStateException("No cameras available on this device.")
        }
        if (requestedId != null && ids.contains(requestedId)) {
            return requestedId
        }
        return ids.firstOrNull { id ->
            val chars = cameraManager.getCameraCharacteristics(id)
            chars.get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK
        } ?: ids.first()
    }

    private fun choosePreviewSize(chars: CameraCharacteristics): Size {
        val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
        val sizes = map?.getOutputSizes(SurfaceTexture::class.java) ?: emptyArray()
        val maxFrameDurationNs = 1_000_000_000L / targetFps.coerceAtLeast(24)

        fun supportsTargetFps(size: Size): Boolean {
            if (map == null) return true
            return try {
                val minDur = map.getOutputMinFrameDuration(SurfaceTexture::class.java, size)
                minDur == 0L || minDur <= maxFrameDurationNs + 1_500_000L
            } catch (_: Throwable) {
                true
            }
        }

        // Prefer full-sensor 4:3 readout (e.g. 1920x1440, 2304x1728, 1440x1080) up to 2560x1920
        // so both Portrait 9:16 and Landscape 16:9 share the uncropped natural sensor FOV at 1.0x.
        val fourByThree = sizes
            .filter { s ->
                s.width in 1280..2560 &&
                    s.height >= 960 &&
                    kotlin.math.abs((s.width.toDouble() / s.height.toDouble()) - (4.0 / 3.0)) < 0.04 &&
                    supportsTargetFps(s)
            }
            .sortedByDescending { it.width * it.height }

        val ideal4x3 = fourByThree.firstOrNull { it.width in 1440..2304 } ?: fourByThree.firstOrNull()
        if (ideal4x3 != null) {
            return ideal4x3
        }

        val preferred = sizes
            .filter { it.width <= 1920 && it.height <= 1080 && supportsTargetFps(it) }
            .maxByOrNull { it.width * it.height }
        return preferred ?: sizes.firstOrNull() ?: Size(1280, 720)
    }

    private fun currentDisplayRotationDegrees(): Int {
        val rotation = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                context.display?.rotation
            } else {
                @Suppress("DEPRECATION")
                (context.getSystemService(Context.WINDOW_SERVICE) as WindowManager).defaultDisplay.rotation
            }
        } catch (_: Throwable) {
            null
        }
        return when (rotation) {
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
    }

    private fun registerDisplayRotationListener() {
        unregisterDisplayRotationListener()
        val listener = object : DisplayManager.DisplayListener {
            override fun onDisplayAdded(displayId: Int) {}
            override fun onDisplayRemoved(displayId: Int) {}
            override fun onDisplayChanged(displayId: Int) {
                glRenderer.displayRotationDeg = currentDisplayRotationDegrees()
            }
        }
        displayListener = listener
        displayManager.registerDisplayListener(listener, null)
    }

    private fun unregisterDisplayRotationListener() {
        displayListener?.let { displayManager.unregisterDisplayListener(it) }
        displayListener = null
    }

    @SuppressLint("MissingPermission")
    private suspend fun openCamera(cameraId: String, handler: Handler): CameraDevice {
        return suspendCancellableCoroutine { cont ->
            cameraManager.openCamera(
                cameraId,
                object : CameraDevice.StateCallback() {
                    override fun onOpened(camera: CameraDevice) {
                        Log.i(TAG, "CAMERA_OPENED cameraId=${camera.id}")
                        if (cont.isActive) {
                            cont.resume(camera)
                        } else {
                            camera.close()
                        }
                    }

                    override fun onDisconnected(camera: CameraDevice) {
                        Log.e(TAG, "CAMERA_DISCONNECTED cameraId=${camera.id}")
                        camera.close()
                        emitEvent(CameraEvent(CameraEventType.CAMERA_ERROR, "Camera disconnected", cameraId))
                        if (cont.isActive) {
                            cont.resumeWithException(IllegalStateException("Camera $cameraId disconnected"))
                        }
                    }

                    override fun onError(camera: CameraDevice, error: Int) {
                        Log.e(TAG, "CAMERA_OPEN_ERROR cameraId=${camera.id} code=$error")
                        camera.close()
                        emitEvent(CameraEvent(CameraEventType.CAMERA_ERROR, "Camera2 error code $error", cameraId))
                        if (cont.isActive) {
                            cont.resumeWithException(IllegalStateException("Camera2 open error $error"))
                        }
                    }
                },
                handler,
            )
        }
    }

    private suspend fun createCaptureSession(
        device: CameraDevice,
        surface: Surface,
        handler: Handler,
    ): CameraCaptureSession {
        return suspendCancellableCoroutine { cont ->
            val config = SessionConfiguration(
                SessionConfiguration.SESSION_REGULAR,
                listOf(OutputConfiguration(surface)),
                { runnable -> handler.post(runnable) },
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(session: CameraCaptureSession) {
                        Log.i(TAG, "CAMERA_SESSION_CONFIGURED cameraId=${device.id}")
                        if (cont.isActive) cont.resume(session)
                    }

                    override fun onConfigureFailed(session: CameraCaptureSession) {
                        Log.e(TAG, "CAMERA_SESSION_CONFIGURE_FAILED cameraId=${device.id}")
                        if (cont.isActive) {
                            cont.resumeWithException(
                                IllegalStateException("CameraCaptureSession configuration failed"),
                            )
                        }
                    }
                },
            )
            device.createCaptureSession(config)
        }
    }

    private fun emitEvent(event: CameraEvent) {
        scope.launch {
            try {
                eventApi.onCameraEvent(event)
            } catch (_: Throwable) {
            }
        }
    }

    companion object {
        private const val TAG = "CreatorLensCam"
    }
}
