package com.creatorlens.app.camera.gl

import android.graphics.SurfaceTexture
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLExt
import android.opengl.EGLSurface
import android.opengl.GLES11Ext
import android.opengl.GLES30
import android.os.Handler
import android.os.HandlerThread
import android.util.Log
import android.view.Surface
import com.creatorlens.app.ColorLookConfig
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.abs

/**
 * Owns the OpenGL ES 3.0 context, Camera2 input OES SurfaceTexture,
 * display-upright orientation normalization, independent 9:16 + 16:9 CropTransforms,
 * dual live Flutter preview consumers (Portrait + Landscape), live 3D LUT / grading
 * state, and primary + secondary encoder EGLSurfaces.
 */
class GlRenderer {
    private var glThread: HandlerThread? = null
    private var glHandler: Handler? = null

    private var eglDisplay: EGLDisplay = EGL14.EGL_NO_DISPLAY
    private var eglContext: EGLContext = EGL14.EGL_NO_CONTEXT
    private var eglConfig: EGLConfig? = null

    private var portraitPreviewEglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
    private var portraitPreviewOutputSurface: Surface? = null
    private var portraitPreviewW: Int = 540
    private var portraitPreviewH: Int = 960

    private var landscapePreviewEglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
    private var landscapePreviewOutputSurface: Surface? = null
    private var landscapePreviewW: Int = 960
    private var landscapePreviewH: Int = 540

    private var primaryEncoderEglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
    private var primaryWidth: Int = 0
    private var primaryHeight: Int = 0
    private var primaryUsesPortraitCrop: Boolean = false
    private var primaryAppliesCustomCrop: Boolean = false

    private var secondaryEncoderEglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
    private var secondaryWidth: Int = 0
    private var secondaryHeight: Int = 0

    private var encoderEpochNs: Long = 0L
    private var lastEncoderPtsNs: Long = -1L
    @Volatile private var encoderPaused: Boolean = false
    private var pauseStartedNs: Long = 0L
    private var pausedAccumulatedNs: Long = 0L

    private val portraitCropTransform = CropTransform().apply {
        setTarget(0.5, 0.5, 1.0, 9.0 / 16.0)
        snapToTarget()
    }
    private val landscapeCropTransform = CropTransform().apply {
        setTarget(0.5, 0.5, 1.0, 16.0 / 9.0)
        snapToTarget()
    }

    private val lutProgram = LutProgram()
    private var oesTextureId: Int = 0
    private var cameraSurfaceTexture: SurfaceTexture? = null
    private var program: ExternalTextureProgram? = null
    private val analysisPrograms = AnalysisPrograms()
    private val texMatrix = FloatArray(16)

    private var cameraWidth: Int = 1920
    private var cameraHeight: Int = 1440
    private var sensorOrientationDeg: Int = 90
    private var isFrontFacingCamera: Boolean = false
    @Volatile var displayRotationDeg: Int = 0
    @Volatile var lastSourceAspectRatio: Double = 0.75
        private set

    @Volatile private var previewMirrorHorizontal: Boolean = false
    @Volatile private var previewFocusPeaking: Boolean = false
    @Volatile private var previewZebras: Boolean = false
    @Volatile private var previewZebraThreshold: Float = 0.92f
    @Volatile private var histogramEnabled: Boolean = false
    private var onHistogramListener: ((List<Double>) -> Unit)? = null
    private var frameCounter: Long = 0L
    private var firstFrameLatch: CountDownLatch? = null
    @Volatile var lastRenderError: String? = null
        private set

    fun setPreviewOverlays(
        mirrorHorizontal: Boolean,
        focusPeaking: Boolean,
        zebras: Boolean,
        zebraThreshold: Float,
        histogram: Boolean,
        onHistogram: ((List<Double>) -> Unit)? = null,
    ) {
        previewMirrorHorizontal = mirrorHorizontal
        previewFocusPeaking = focusPeaking
        previewZebras = zebras
        previewZebraThreshold = zebraThreshold
        histogramEnabled = histogram
        if (onHistogram != null) {
            onHistogramListener = onHistogram
        }
    }

    fun updateColorLook(look: ColorLookConfig) {
        lutProgram.updateLook(look)
    }

    fun setEncoderPaused(paused: Boolean) {
        val handler = glHandler ?: return
        handler.post {
            if (paused && !encoderPaused) {
                encoderPaused = true
                pauseStartedNs = System.nanoTime()
            } else if (!paused && encoderPaused) {
                pausedAccumulatedNs += (System.nanoTime() - pauseStartedNs).coerceAtLeast(0L)
                encoderPaused = false
            }
        }
    }

    fun updateCropTarget(
        centerX: Double,
        centerY: Double,
        zoom: Double,
        targetAspectRatio: Double,
        isLandscapeTarget: Boolean = false,
        snapImmediately: Boolean = false,
    ) {
        val target = if (isLandscapeTarget) landscapeCropTransform else portraitCropTransform
        target.setTarget(centerX, centerY, zoom, targetAspectRatio)
        if (snapImmediately) {
            target.snapToTarget()
        }
    }

    fun initialize(
        portraitPreviewSurfaceTexture: SurfaceTexture,
        portraitPreviewWidth: Int,
        portraitPreviewHeight: Int,
        landscapePreviewSurfaceTexture: SurfaceTexture,
        landscapePreviewWidth: Int,
        landscapePreviewHeight: Int,
        cameraWidth: Int,
        cameraHeight: Int,
        sensorOrientationDeg: Int,
        isFrontFacing: Boolean,
        initialDisplayRotationDeg: Int,
    ): SurfaceTexture {
        release()
        this.portraitPreviewW = portraitPreviewWidth
        this.portraitPreviewH = portraitPreviewHeight
        this.landscapePreviewW = landscapePreviewWidth
        this.landscapePreviewH = landscapePreviewHeight
        this.cameraWidth = cameraWidth
        this.cameraHeight = cameraHeight
        this.sensorOrientationDeg = sensorOrientationDeg
        this.isFrontFacingCamera = isFrontFacing
        this.displayRotationDeg = initialDisplayRotationDeg
        this.frameCounter = 0L
        this.lastRenderError = null
        this.firstFrameLatch = CountDownLatch(1)

        portraitPreviewSurfaceTexture.setDefaultBufferSize(portraitPreviewWidth, portraitPreviewHeight)
        landscapePreviewSurfaceTexture.setDefaultBufferSize(landscapePreviewWidth, landscapePreviewHeight)

        val thread = HandlerThread("CreatorLensGL").apply { start() }
        glThread = thread
        val handler = Handler(thread.looper)
        glHandler = handler

        val latch = CountDownLatch(1)
        var initError: Throwable? = null
        handler.post {
            try {
                initEgl(portraitPreviewSurfaceTexture, landscapePreviewSurfaceTexture)
            } catch (t: Throwable) {
                initError = t
            } finally {
                latch.countDown()
            }
        }
        latch.await(5, TimeUnit.SECONDS)
        initError?.let { throw it }

        return requireNotNull(cameraSurfaceTexture) {
            "GL initialization failed to create camera SurfaceTexture"
        }
    }

    fun awaitFirstFrameRendered(timeoutMs: Long): Boolean {
        val latch = firstFrameLatch ?: return false
        return latch.await(timeoutMs, TimeUnit.MILLISECONDS)
    }

    fun attachEncoderSurfaces(
        primarySurface: Surface,
        primaryWidth: Int,
        primaryHeight: Int,
        primaryUsesPortraitCrop: Boolean,
        primaryAppliesCustomCrop: Boolean,
        secondarySurface: Surface?,
        secondaryWidth: Int,
        secondaryHeight: Int,
        sessionEpochNs: Long,
    ) {
        val handler = glHandler ?: throw IllegalStateException("GL thread not initialized")
        val latch = CountDownLatch(1)
        var attachError: Throwable? = null
        handler.post {
            try {
                detachEncoderSurfacesInternal()
                val config = eglConfig ?: throw IllegalStateException("EGLConfig missing")

                primaryEncoderEglSurface = EGL14.eglCreateWindowSurface(
                    eglDisplay,
                    config,
                    primarySurface,
                    intArrayOf(EGL14.EGL_NONE),
                    0,
                )
                if (primaryEncoderEglSurface == EGL14.EGL_NO_SURFACE) {
                    throw IllegalStateException("Failed to create primary encoder EGLSurface")
                }
                this.primaryWidth = primaryWidth
                this.primaryHeight = primaryHeight
                this.primaryUsesPortraitCrop = primaryUsesPortraitCrop
                this.primaryAppliesCustomCrop = primaryAppliesCustomCrop

                if (secondarySurface != null && secondaryWidth > 0 && secondaryHeight > 0) {
                    secondaryEncoderEglSurface = EGL14.eglCreateWindowSurface(
                        eglDisplay,
                        config,
                        secondarySurface,
                        intArrayOf(EGL14.EGL_NONE),
                        0,
                    )
                    if (secondaryEncoderEglSurface == EGL14.EGL_NO_SURFACE) {
                        throw IllegalStateException("Failed to create secondary encoder EGLSurface")
                    }
                    this.secondaryWidth = secondaryWidth
                    this.secondaryHeight = secondaryHeight
                }

                this.encoderEpochNs = sessionEpochNs
                this.lastEncoderPtsNs = -1L
                this.encoderPaused = false
                this.pausedAccumulatedNs = 0L
                val lutTex = lutProgram.syncTextureIfNeeded()
                val activeLook = lutProgram.activeLook
                lutProgram.setRecordingLocked(true)
                Log.i(
                    TAG,
                    "RECORDING_COLOR_CONFIG baked=${activeLook.bakeIntoRecording} lookId=${activeLook.lookId} " +
                        "lutSize=${activeLook.lutSize} lutTex=$lutTex intensity=${activeLook.lutIntensity}",
                )
            } catch (t: Throwable) {
                detachEncoderSurfacesInternal()
                attachError = t
            } finally {
                latch.countDown()
            }
        }
        latch.await(3, TimeUnit.SECONDS)
        attachError?.let { throw it }
    }

    fun detachEncoderSurfaces() {
        val handler = glHandler ?: return
        val latch = CountDownLatch(1)
        handler.post {
            detachEncoderSurfacesInternal()
            latch.countDown()
        }
        latch.await(2, TimeUnit.SECONDS)
    }

    private fun initEgl(
        portraitPreviewSurfaceTexture: SurfaceTexture,
        landscapePreviewSurfaceTexture: SurfaceTexture,
    ) {
        eglDisplay = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        if (eglDisplay == EGL14.EGL_NO_DISPLAY) {
            throw IllegalStateException("Unable to get EGL14 display")
        }
        val version = IntArray(2)
        if (!EGL14.eglInitialize(eglDisplay, version, 0, version, 1)) {
            throw IllegalStateException("Unable to initialize EGL14")
        }

        val configAttribs = intArrayOf(
            EGL14.EGL_RED_SIZE, 8,
            EGL14.EGL_GREEN_SIZE, 8,
            EGL14.EGL_BLUE_SIZE, 8,
            EGL14.EGL_ALPHA_SIZE, 8,
            EGL14.EGL_RENDERABLE_TYPE, 0x0040,
            0x3142, 1,
            EGL14.EGL_NONE,
        )
        val configs = arrayOfNulls<EGLConfig>(1)
        val numConfigs = IntArray(1)
        EGL14.eglChooseConfig(eglDisplay, configAttribs, 0, configs, 0, 1, numConfigs, 0)
        val config = configs[0] ?: throw IllegalStateException("No ES3 recordable EGLConfig found")
        eglConfig = config

        val ctxAttribs = intArrayOf(
            EGL14.EGL_CONTEXT_CLIENT_VERSION, 3,
            EGL14.EGL_NONE,
        )
        eglContext = EGL14.eglCreateContext(eglDisplay, config, EGL14.EGL_NO_CONTEXT, ctxAttribs, 0)
        if (eglContext == EGL14.EGL_NO_CONTEXT) {
            throw IllegalStateException("Failed to create OpenGL ES 3.0 context")
        }

        val pSurface = Surface(portraitPreviewSurfaceTexture)
        portraitPreviewOutputSurface = pSurface
        portraitPreviewEglSurface = EGL14.eglCreateWindowSurface(
            eglDisplay,
            config,
            pSurface,
            intArrayOf(EGL14.EGL_NONE),
            0,
        )
        if (portraitPreviewEglSurface == EGL14.EGL_NO_SURFACE) {
            val eglErr = EGL14.eglGetError()
            throw IllegalStateException("Failed to create portrait preview EGLSurface: 0x${eglErr.toString(16)}")
        }

        val lSurface = Surface(landscapePreviewSurfaceTexture)
        landscapePreviewOutputSurface = lSurface
        landscapePreviewEglSurface = EGL14.eglCreateWindowSurface(
            eglDisplay,
            config,
            lSurface,
            intArrayOf(EGL14.EGL_NONE),
            0,
        )
        if (landscapePreviewEglSurface == EGL14.EGL_NO_SURFACE) {
            val eglErr = EGL14.eglGetError()
            throw IllegalStateException("Failed to create landscape preview EGLSurface: 0x${eglErr.toString(16)}")
        }

        if (!EGL14.eglMakeCurrent(eglDisplay, portraitPreviewEglSurface, portraitPreviewEglSurface, eglContext)) {
            val eglErr = EGL14.eglGetError()
            throw IllegalStateException("eglMakeCurrent failed during init: 0x${eglErr.toString(16)}")
        }

        val textures = IntArray(1)
        GLES30.glGenTextures(1, textures, 0)
        oesTextureId = textures[0]
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTextureId)
        GLES30.glTexParameteri(
            GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            GLES30.GL_TEXTURE_MIN_FILTER,
            GLES30.GL_LINEAR,
        )
        GLES30.glTexParameteri(
            GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            GLES30.GL_TEXTURE_MAG_FILTER,
            GLES30.GL_LINEAR,
        )
        GLES30.glTexParameteri(
            GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            GLES30.GL_TEXTURE_WRAP_S,
            GLES30.GL_CLAMP_TO_EDGE,
        )
        GLES30.glTexParameteri(
            GLES11Ext.GL_TEXTURE_EXTERNAL_OES,
            GLES30.GL_TEXTURE_WRAP_T,
            GLES30.GL_CLAMP_TO_EDGE,
        )
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, 0)

        program = ExternalTextureProgram()
        cameraSurfaceTexture = SurfaceTexture(oesTextureId).apply {
            setDefaultBufferSize(cameraWidth, cameraHeight)
            setOnFrameAvailableListener({ renderFrame() }, glHandler)
        }
        Log.i(
            TAG,
            "EGL_AND_OES_INITIALIZED oesTex=$oesTextureId camStream=${cameraWidth}x$cameraHeight " +
                "portraitPreview=${portraitPreviewW}x$portraitPreviewH landscapePreview=${landscapePreviewW}x$landscapePreviewH",
        )
    }

    private fun computeUprightGeometry(): Pair<Int, Double> {
        val dispRot = ((displayRotationDeg % 360) + 360) % 360
        // SurfaceTexture texMatrix swaps X and Y axes when Camera2 HAL attaches buffer rotation (90/270).
        val texMatrixSwapsAxes = abs(texMatrix[0]) < 0.5f && abs(texMatrix[4]) > 0.5f
        val shaderRot = if (texMatrixSwapsAxes) {
            dispRot
        } else {
            val baseRot = if (isFrontFacingCamera) {
                (sensorOrientationDeg + dispRot) % 360
            } else {
                (sensorOrientationDeg - dispRot + 360) % 360
            }
            // If sensor is already portrait-natural relative to raw buffer, compensate clockwise
            baseRot
        }

        val portraitAspectBaseW = if (texMatrixSwapsAxes) cameraHeight.toDouble() else cameraWidth.toDouble()
        val portraitAspectBaseH = if (texMatrixSwapsAxes) cameraWidth.toDouble() else cameraHeight.toDouble()
        val swapForShaderRot = (shaderRot == 90 || shaderRot == 270)
        val uprightW = if (swapForShaderRot) portraitAspectBaseH else portraitAspectBaseW
        val uprightH = if (swapForShaderRot) portraitAspectBaseW else portraitAspectBaseH
        val uprightAspect = (uprightW / uprightH.coerceAtLeast(1.0)).coerceIn(0.4, 2.5)
        return shaderRot to uprightAspect
    }

    private fun renderFrame() {
        val camTex = cameraSurfaceTexture ?: return
        val prog = program ?: return
        if (eglDisplay == EGL14.EGL_NO_DISPLAY ||
            portraitPreviewEglSurface == EGL14.EGL_NO_SURFACE ||
            landscapePreviewEglSurface == EGL14.EGL_NO_SURFACE
        ) {
            return
        }

        val lutTexId = lutProgram.syncTextureIfNeeded()
        val look = lutProgram.activeLook
        val portraitCrop: CropMath.CropRect
        val landscapeCrop: CropMath.CropRect
        val shaderRotDeg: Int
        val sourceAspect: Double

        try {
            if (frameCounter == 0L) {
                Log.i(TAG, "CAMERA_FRAME_RECEIVED (first frame)")
            }
            if (!EGL14.eglMakeCurrent(eglDisplay, portraitPreviewEglSurface, portraitPreviewEglSurface, eglContext)) {
                val eglErr = EGL14.eglGetError()
                lastRenderError = "eglMakeCurrent(portraitPreview) failed: 0x${eglErr.toString(16)}"
                Log.e(TAG, lastRenderError!!)
                return
            }
            camTex.updateTexImage()
            camTex.getTransformMatrix(texMatrix)
            frameCounter++

            val geom = computeUprightGeometry()
            shaderRotDeg = geom.first
            sourceAspect = geom.second
            lastSourceAspectRatio = sourceAspect

            if (frameCounter == 1L || frameCounter % 120L == 0L) {
                Log.i(
                    TAG,
                    "SURFACETEXTURE_UPDATED frame=$frameCounter rot=$shaderRotDeg srcAspect=${"%.3f".format(sourceAspect)} " +
                        "texMatrix=${texMatrix.joinToString(",") { "%.2f".format(it) }}",
                )
            }

            portraitCrop = portraitCropTransform.stepAndComputeRect(sourceAspectRatio = sourceAspect)
            landscapeCrop = landscapeCropTransform.stepAndComputeRect(sourceAspectRatio = sourceAspect)

            // Consumer A: Upper Portrait 9:16 Live Preview
            GLES30.glViewport(0, 0, portraitPreviewW, portraitPreviewH)
            GLES30.glClearColor(0f, 0f, 0f, 1f)
            GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
            prog.draw(
                oesTextureId = oesTextureId,
                texMatrix = texMatrix,
                displayRotationDeg = shaderRotDeg,
                mirrorHorizontal = previewMirrorHorizontal,
                focusPeaking = previewFocusPeaking,
                zebras = previewZebras,
                zebraThreshold = previewZebraThreshold,
                viewportWidth = portraitPreviewW,
                viewportHeight = portraitPreviewH,
                cropMinU = portraitCrop.minU,
                cropMinV = portraitCrop.minV,
                cropSpanU = portraitCrop.spanU,
                cropSpanV = portraitCrop.spanV,
                colorLook = look,
                lutTextureId = lutTexId,
                respectSplitPreview = true,
            )
            if (!EGL14.eglSwapBuffers(eglDisplay, portraitPreviewEglSurface)) {
                val eglErr = EGL14.eglGetError()
                lastRenderError = "eglSwapBuffers(portraitPreview) failed: 0x${eglErr.toString(16)}"
                Log.e(TAG, lastRenderError!!)
                return
            }

            // Consumer B: Lower Landscape 16:9 Live Preview
            if (!EGL14.eglMakeCurrent(eglDisplay, landscapePreviewEglSurface, landscapePreviewEglSurface, eglContext)) {
                val eglErr = EGL14.eglGetError()
                lastRenderError = "eglMakeCurrent(landscapePreview) failed: 0x${eglErr.toString(16)}"
                Log.e(TAG, lastRenderError!!)
                return
            }
            GLES30.glViewport(0, 0, landscapePreviewW, landscapePreviewH)
            GLES30.glClearColor(0f, 0f, 0f, 1f)
            GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
            prog.draw(
                oesTextureId = oesTextureId,
                texMatrix = texMatrix,
                displayRotationDeg = shaderRotDeg,
                mirrorHorizontal = previewMirrorHorizontal,
                focusPeaking = previewFocusPeaking,
                zebras = previewZebras,
                zebraThreshold = previewZebraThreshold,
                viewportWidth = landscapePreviewW,
                viewportHeight = landscapePreviewH,
                cropMinU = landscapeCrop.minU,
                cropMinV = landscapeCrop.minV,
                cropSpanU = landscapeCrop.spanU,
                cropSpanV = landscapeCrop.spanV,
                colorLook = look,
                lutTextureId = lutTexId,
                respectSplitPreview = true,
            )
            if (!EGL14.eglSwapBuffers(eglDisplay, landscapePreviewEglSurface)) {
                val eglErr = EGL14.eglGetError()
                lastRenderError = "eglSwapBuffers(landscapePreview) failed: 0x${eglErr.toString(16)}"
                Log.e(TAG, lastRenderError!!)
                return
            }

            lastRenderError = null
            if (frameCounter == 1L || frameCounter % 120L == 0L) {
                Log.i(TAG, "GL_RENDER_SUCCESS frame=$frameCounter")
                Log.i(
                    TAG,
                    "PREVIEW_FRAME_RENDERED frame=$frameCounter portrait=${portraitPreviewW}x$portraitPreviewH " +
                        "landscape=${landscapePreviewW}x$landscapePreviewH",
                )
            }
            firstFrameLatch?.countDown()
        } catch (t: Throwable) {
            lastRenderError = t.message ?: t.javaClass.simpleName
            Log.e(TAG, "PREVIEW_RENDER_FAILED frame=$frameCounter: $lastRenderError", t)
            return
        }

        if (histogramEnabled && (frameCounter % 4L == 0L)) {
            val bins = analysisPrograms.computeHistogram(oesTextureId, texMatrix, prog)
            onHistogramListener?.invoke(bins)
        }

        if (encoderPaused) return

        val hasPrimary = primaryEncoderEglSurface != EGL14.EGL_NO_SURFACE
        val hasSecondary = secondaryEncoderEglSurface != EGL14.EGL_NO_SURFACE
        if (!hasPrimary && !hasSecondary) return

        val rawPtsNs = (System.nanoTime() - encoderEpochNs - pausedAccumulatedNs).coerceAtLeast(0L)
        val ptsNs = if (rawPtsNs <= lastEncoderPtsNs) lastEncoderPtsNs + 1000L else rawPtsNs
        lastEncoderPtsNs = ptsNs

        val bakeLook = if (look.bakeIntoRecording) look else null
        val bakeLutTex = if (look.bakeIntoRecording) lutTexId else 0

        // Consumer C: Primary video encoder (Landscape 16:9 or Single mode)
        if (hasPrimary) {
            EGL14.eglMakeCurrent(eglDisplay, primaryEncoderEglSurface, primaryEncoderEglSurface, eglContext)
            GLES30.glViewport(0, 0, primaryWidth, primaryHeight)
            GLES30.glClearColor(0f, 0f, 0f, 1f)
            GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
            val cropForPrimary = if (primaryAppliesCustomCrop || primaryUsesPortraitCrop) {
                portraitCrop
            } else {
                landscapeCrop
            }
            prog.draw(
                oesTextureId = oesTextureId,
                texMatrix = texMatrix,
                displayRotationDeg = shaderRotDeg,
                viewportWidth = primaryWidth,
                viewportHeight = primaryHeight,
                cropMinU = cropForPrimary.minU,
                cropMinV = cropForPrimary.minV,
                cropSpanU = cropForPrimary.spanU,
                cropSpanV = cropForPrimary.spanV,
                colorLook = bakeLook,
                lutTextureId = bakeLutTex,
                respectSplitPreview = false,
            )
            EGLExt.eglPresentationTimeANDROID(eglDisplay, primaryEncoderEglSurface, ptsNs)
            EGL14.eglSwapBuffers(eglDisplay, primaryEncoderEglSurface)
        }

        // Consumer D: Secondary Portrait 9:16 encoder (in Dual mode)
        if (hasSecondary) {
            EGL14.eglMakeCurrent(eglDisplay, secondaryEncoderEglSurface, secondaryEncoderEglSurface, eglContext)
            GLES30.glViewport(0, 0, secondaryWidth, secondaryHeight)
            GLES30.glClearColor(0f, 0f, 0f, 1f)
            GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
            prog.draw(
                oesTextureId = oesTextureId,
                texMatrix = texMatrix,
                displayRotationDeg = shaderRotDeg,
                viewportWidth = secondaryWidth,
                viewportHeight = secondaryHeight,
                cropMinU = portraitCrop.minU,
                cropMinV = portraitCrop.minV,
                cropSpanU = portraitCrop.spanU,
                cropSpanV = portraitCrop.spanV,
                colorLook = bakeLook,
                lutTextureId = bakeLutTex,
                respectSplitPreview = false,
            )
            EGLExt.eglPresentationTimeANDROID(eglDisplay, secondaryEncoderEglSurface, ptsNs)
            EGL14.eglSwapBuffers(eglDisplay, secondaryEncoderEglSurface)
        }
    }

    private fun detachEncoderSurfacesInternal() {
        if (eglDisplay != EGL14.EGL_NO_DISPLAY) {
            if (portraitPreviewEglSurface != EGL14.EGL_NO_SURFACE) {
                EGL14.eglMakeCurrent(eglDisplay, portraitPreviewEglSurface, portraitPreviewEglSurface, eglContext)
            }
            if (primaryEncoderEglSurface != EGL14.EGL_NO_SURFACE) {
                EGL14.eglDestroySurface(eglDisplay, primaryEncoderEglSurface)
                primaryEncoderEglSurface = EGL14.EGL_NO_SURFACE
            }
            if (secondaryEncoderEglSurface != EGL14.EGL_NO_SURFACE) {
                EGL14.eglDestroySurface(eglDisplay, secondaryEncoderEglSurface)
                secondaryEncoderEglSurface = EGL14.EGL_NO_SURFACE
            }
        }
        primaryWidth = 0
        primaryHeight = 0
        primaryUsesPortraitCrop = false
        primaryAppliesCustomCrop = false
        secondaryWidth = 0
        secondaryHeight = 0
        encoderPaused = false
        pausedAccumulatedNs = 0L
        lutProgram.setRecordingLocked(false)
    }

    fun release() {
        val handler = glHandler
        val thread = glThread
        if (handler != null && thread != null && thread.isAlive) {
            val latch = CountDownLatch(1)
            handler.post {
                releaseInternal()
                latch.countDown()
            }
            latch.await(2, TimeUnit.SECONDS)
            thread.quitSafely()
        } else {
            releaseInternal()
        }
        glHandler = null
        glThread = null
    }

    private fun releaseInternal() {
        detachEncoderSurfacesInternal()
        analysisPrograms.release()
        lutProgram.release()

        cameraSurfaceTexture?.setOnFrameAvailableListener(null)
        cameraSurfaceTexture?.release()
        cameraSurfaceTexture = null

        program?.release()
        program = null

        if (oesTextureId != 0) {
            GLES30.glDeleteTextures(1, intArrayOf(oesTextureId), 0)
            oesTextureId = 0
        }

        if (eglDisplay != EGL14.EGL_NO_DISPLAY) {
            EGL14.eglMakeCurrent(
                eglDisplay,
                EGL14.EGL_NO_SURFACE,
                EGL14.EGL_NO_SURFACE,
                EGL14.EGL_NO_CONTEXT,
            )
            if (portraitPreviewEglSurface != EGL14.EGL_NO_SURFACE) {
                EGL14.eglDestroySurface(eglDisplay, portraitPreviewEglSurface)
                portraitPreviewEglSurface = EGL14.EGL_NO_SURFACE
            }
            if (landscapePreviewEglSurface != EGL14.EGL_NO_SURFACE) {
                EGL14.eglDestroySurface(eglDisplay, landscapePreviewEglSurface)
                landscapePreviewEglSurface = EGL14.EGL_NO_SURFACE
            }
            if (eglContext != EGL14.EGL_NO_CONTEXT) {
                EGL14.eglDestroyContext(eglDisplay, eglContext)
                eglContext = EGL14.EGL_NO_CONTEXT
            }
            EGL14.eglTerminate(eglDisplay)
            eglDisplay = EGL14.EGL_NO_DISPLAY
        }

        portraitPreviewOutputSurface?.release()
        portraitPreviewOutputSurface = null
        landscapePreviewOutputSurface?.release()
        landscapePreviewOutputSurface = null
        eglConfig = null
    }

    companion object {
        private const val TAG = "CreatorLensGL"
    }
}
