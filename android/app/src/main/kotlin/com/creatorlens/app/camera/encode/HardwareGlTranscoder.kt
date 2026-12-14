package com.creatorlens.app.camera.encode

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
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
import com.creatorlens.app.camera.gl.CropMath
import com.creatorlens.app.camera.gl.ExternalTextureProgram
import com.creatorlens.app.camera.gl.LutProgram
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicReference

/**
 * Pure-Android hardware decode -> OpenGL ES 3.0 crop/grade -> hardware encode + AAC audio passthrough
 * pipeline used when Media3 Transformer stalls on fragmented MP4 inputs or Mali GPU memory limits.
 */
object HardwareGlTranscoder {
    private const val TAG = "CreatorLensGlTranscode"
    private const val EGL_RECORDABLE_ANDROID = 0x3142

    fun transcode(
        sourceFile: File,
        outFile: File,
        targetWidth: Int,
        targetHeight: Int,
        videoBitrateBps: Int,
        videoMime: String,
        cropRect: CropMath.CropRect? = null,
        colorLook: ColorLookConfig? = null,
        isCancelled: () -> Boolean,
        onProgress: (Double) -> Unit,
    ): Long {
        if (outFile.exists()) outFile.delete()

        val videoExtractor = MediaExtractor()
        var audioExtractor: MediaExtractor? = null
        var decoder: MediaCodec? = null
        var encoder: VideoEncoder? = null
        var muxerSink: MuxerSink? = null
        var frameThread: HandlerThread? = null
        var surfaceTexture: android.graphics.SurfaceTexture? = null
        var decoderSurface: Surface? = null
        var program: ExternalTextureProgram? = null
        var lutProgram: LutProgram? = null
        var eglDisplay: EGLDisplay = EGL14.EGL_NO_DISPLAY
        var eglContext: EGLContext = EGL14.EGL_NO_CONTEXT
        var eglSurface: EGLSurface = EGL14.EGL_NO_SURFACE
        var oesTextureId = 0

        try {
            videoExtractor.setDataSource(sourceFile.absolutePath)
            var videoTrackIndex = -1
            var audioTrackIndex = -1
            var videoFormat: MediaFormat? = null
            var audioFormat: MediaFormat? = null

            for (i in 0 until videoExtractor.trackCount) {
                val fmt = videoExtractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                if (videoTrackIndex < 0 && mime.startsWith("video/")) {
                    videoTrackIndex = i
                    videoFormat = fmt
                } else if (audioTrackIndex < 0 && mime.startsWith("audio/")) {
                    audioTrackIndex = i
                    audioFormat = fmt
                }
            }
            val srcVideoFmt = videoFormat ?: throw IllegalStateException("No video track in ${sourceFile.name}")
            val srcVideoMime = srcVideoFmt.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalStateException("Missing video MIME")
            videoExtractor.selectTrack(videoTrackIndex)

            val srcW = srcVideoFmt.getInteger(MediaFormat.KEY_WIDTH)
            val srcH = srcVideoFmt.getInteger(MediaFormat.KEY_HEIGHT)
            val rotationDeg = if (srcVideoFmt.containsKey(MediaFormat.KEY_ROTATION)) {
                srcVideoFmt.getInteger(MediaFormat.KEY_ROTATION)
            } else {
                0
            }
            val effectiveSrcAspect = if (rotationDeg == 90 || rotationDeg == 270) {
                srcH.toDouble() / srcW.coerceAtLeast(1)
            } else {
                srcW.toDouble() / srcH.coerceAtLeast(1)
            }
            val fps = if (srcVideoFmt.containsKey(MediaFormat.KEY_FRAME_RATE)) {
                srcVideoFmt.getInteger(MediaFormat.KEY_FRAME_RATE).coerceIn(15, 120)
            } else {
                30
            }
            val durationUs = if (srcVideoFmt.containsKey(MediaFormat.KEY_DURATION)) {
                srcVideoFmt.getLong(MediaFormat.KEY_DURATION).coerceAtLeast(1L)
            } else {
                1L
            }

            val resolvedCrop = cropRect ?: CropMath.computeRect(
                centerX = 0.5,
                centerY = 0.5,
                zoom = 1.0,
                sourceAspectRatio = effectiveSrcAspect,
                targetAspectRatio = targetWidth.toDouble() / targetHeight.coerceAtLeast(1),
            )

            val hasAudio = audioTrackIndex >= 0 && audioFormat != null
            val sink = MuxerSink(outFile, expectAudioTrack = hasAudio)
            muxerSink = sink
            if (hasAudio && audioFormat != null) {
                sink.setAudioFormat(audioFormat)
            }

            val pipelineError = AtomicReference<Throwable?>(null)
            val vEnc = VideoEncoder(
                width = targetWidth,
                height = targetHeight,
                fps = fps,
                bitrateBps = videoBitrateBps,
                mimeType = videoMime,
                muxerSink = sink,
                onFirstFrameAccepted = {},
                onError = { err -> pipelineError.compareAndSet(null, err) },
            )
            encoder = vEnc
            vEnc.start()

            // Set up dedicated EGL14 + GLES 3.0 surface targeting vEnc.inputSurface
            eglDisplay = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
            if (eglDisplay == EGL14.EGL_NO_DISPLAY) {
                throw IllegalStateException("eglGetDisplay failed")
            }
            val version = IntArray(2)
            if (!EGL14.eglInitialize(eglDisplay, version, 0, version, 1)) {
                throw IllegalStateException("eglInitialize failed")
            }
            val cfgAttribs = intArrayOf(
                EGL14.EGL_RED_SIZE, 8,
                EGL14.EGL_GREEN_SIZE, 8,
                EGL14.EGL_BLUE_SIZE, 8,
                EGL14.EGL_ALPHA_SIZE, 8,
                EGL14.EGL_RENDERABLE_TYPE, 0x0040,
                EGL_RECORDABLE_ANDROID, 1,
                EGL14.EGL_NONE,
            )
            val configs = arrayOfNulls<EGLConfig>(1)
            val numConfigs = IntArray(1)
            EGL14.eglChooseConfig(eglDisplay, cfgAttribs, 0, configs, 0, 1, numConfigs, 0)
            val eglConfig = configs[0] ?: throw IllegalStateException("No compatible EGLConfig")

            eglContext = EGL14.eglCreateContext(
                eglDisplay,
                eglConfig,
                EGL14.EGL_NO_CONTEXT,
                intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE),
                0,
            )
            if (eglContext == EGL14.EGL_NO_CONTEXT) {
                throw IllegalStateException("eglCreateContext failed")
            }
            eglSurface = EGL14.eglCreateWindowSurface(
                eglDisplay,
                eglConfig,
                vEnc.inputSurface,
                intArrayOf(EGL14.EGL_NONE),
                0,
            )
            if (eglSurface == EGL14.EGL_NO_SURFACE) {
                throw IllegalStateException("eglCreateWindowSurface failed")
            }
            if (!EGL14.eglMakeCurrent(eglDisplay, eglSurface, eglSurface, eglContext)) {
                throw IllegalStateException("eglMakeCurrent failed")
            }

            val texIds = IntArray(1)
            GLES30.glGenTextures(1, texIds, 0)
            oesTextureId = texIds[0]
            GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTextureId)
            GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
            GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
            GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, 0)

            val ht = HandlerThread("CreatorLensTranscodeTex").apply { start() }
            frameThread = ht
            val frameHandler = Handler(ht.looper)
            val frameSync = Object()
            var frameAvailable = false

            val st = android.graphics.SurfaceTexture(oesTextureId).apply {
                setOnFrameAvailableListener({
                    synchronized(frameSync) {
                        frameAvailable = true
                        frameSync.notifyAll()
                    }
                }, frameHandler)
            }
            surfaceTexture = st
            val decSurface = Surface(st)
            decoderSurface = decSurface

            val dec = MediaCodec.createDecoderByType(srcVideoMime)
            decoder = dec
            dec.configure(srcVideoFmt, decSurface, null, 0)
            dec.start()

            val glProg = ExternalTextureProgram()
            program = glProg
            var lutTexId = 0
            if (colorLook != null) {
                val lp = LutProgram()
                lutProgram = lp
                lp.updateLook(colorLook)
                lutTexId = lp.syncTextureIfNeeded()
            }

            // Copy audio track directly (bit-exact AAC) on a dedicated thread
            var audioThread: Thread? = null
            if (hasAudio) {
                val aExt = MediaExtractor()
                audioExtractor = aExt
                aExt.setDataSource(sourceFile.absolutePath)
                aExt.selectTrack(audioTrackIndex)
                audioThread = Thread({
                    try {
                        val maxInput = if (audioFormat!!.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                            audioFormat.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE).coerceAtLeast(64 * 1024)
                        } else {
                            256 * 1024
                        }
                        val buf = ByteBuffer.allocateDirect(maxInput)
                        val info = MediaCodec.BufferInfo()
                        while (!isCancelled() && pipelineError.get() == null) {
                            buf.clear()
                            val sampleSize = aExt.readSampleData(buf, 0)
                            if (sampleSize < 0) break
                            val ptsUs = aExt.sampleTime
                            val sampleFlags = aExt.sampleFlags
                            var codecFlags = 0
                            if ((sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                                codecFlags = codecFlags or MediaCodec.BUFFER_FLAG_KEY_FRAME
                            }
                            buf.position(0)
                            buf.limit(sampleSize)
                            info.set(0, sampleSize, ptsUs.coerceAtLeast(0L), codecFlags)
                            sink.writeAudioSample(buf, info)
                            aExt.advance()
                        }
                    } catch (t: Throwable) {
                        pipelineError.compareAndSet(null, t)
                    }
                }, "CreatorLensAudioCopy").apply { start() }
            }

            val texMatrix = FloatArray(16)
            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false

            Log.i(
                TAG,
                "GL_TRANSCODE_START src=${sourceFile.name} (${srcW}x$srcH) target=${targetWidth}x$targetHeight crop=[${resolvedCrop.minU},${resolvedCrop.minV},${resolvedCrop.spanU},${resolvedCrop.spanV}]",
            )

            while (!outputDone) {
                if (isCancelled()) throw IllegalStateException("Export cancelled")
                pipelineError.get()?.let { throw it }

                if (!inputDone) {
                    val inIdx = dec.dequeueInputBuffer(10_000L)
                    if (inIdx >= 0) {
                        val inBuf = dec.getInputBuffer(inIdx)
                        if (inBuf != null) {
                            val sampleSize = videoExtractor.readSampleData(inBuf, 0)
                            if (sampleSize < 0) {
                                dec.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                inputDone = true
                            } else {
                                val ptsUs = videoExtractor.sampleTime
                                dec.queueInputBuffer(inIdx, 0, sampleSize, ptsUs, 0)
                                videoExtractor.advance()
                            }
                        }
                    }
                }

                val outIdx = dec.dequeueOutputBuffer(bufferInfo, 10_000L)
                when {
                    outIdx >= 0 -> {
                        val isEos = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                        val doRender = bufferInfo.size > 0 &&
                            (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0
                        if (doRender) {
                            synchronized(frameSync) {
                                frameAvailable = false
                            }
                            dec.releaseOutputBuffer(outIdx, true)
                            synchronized(frameSync) {
                                val deadlineMs = System.currentTimeMillis() + 1_000L
                                while (!frameAvailable) {
                                    val rem = deadlineMs - System.currentTimeMillis()
                                    if (rem <= 0L) {
                                        throw IllegalStateException("Timed out waiting for decoded video frame")
                                    }
                                    frameSync.wait(rem)
                                }
                                frameAvailable = false
                            }
                            st.updateTexImage()
                            st.getTransformMatrix(texMatrix)

                            GLES30.glViewport(0, 0, targetWidth, targetHeight)
                            GLES30.glClearColor(0f, 0f, 0f, 1f)
                            GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT)
                            glProg.draw(
                                oesTextureId = oesTextureId,
                                texMatrix = texMatrix,
                                displayRotationDeg = 0,
                                mirrorHorizontal = false,
                                viewportWidth = targetWidth,
                                viewportHeight = targetHeight,
                                cropMinU = resolvedCrop.minU,
                                cropMinV = resolvedCrop.minV,
                                cropSpanU = resolvedCrop.spanU,
                                cropSpanV = resolvedCrop.spanV,
                                colorLook = colorLook,
                                lutTextureId = lutTexId,
                                respectSplitPreview = false,
                            )
                            EGLExt.eglPresentationTimeANDROID(
                                eglDisplay,
                                eglSurface,
                                bufferInfo.presentationTimeUs.coerceAtLeast(0L) * 1_000L,
                            )
                            EGL14.eglSwapBuffers(eglDisplay, eglSurface)
                            onProgress((bufferInfo.presentationTimeUs.toDouble() / durationUs).coerceIn(0.0, 0.99))
                        } else {
                            dec.releaseOutputBuffer(outIdx, false)
                        }
                        if (isEos) {
                            outputDone = true
                        }
                    }
                }
            }

            audioThread?.join(15_000L)
            pipelineError.get()?.let { throw it }

            vEnc.stop()
            val encodedDurationMs = sink.durationMs()
            sink.close()
            onProgress(1.0)
            Log.i(
                TAG,
                "GL_TRANSCODE_COMPLETED out=${outFile.name} size=${outFile.length()} durationMs=$encodedDurationMs fps=${"%.2f".format(vEnc.measuredFps())}",
            )
            return encodedDurationMs
        } catch (t: Throwable) {
            Log.e(TAG, "GL_TRANSCODE_FAILED out=${outFile.name}", t)
            runCatching { encoder?.stop() }
            runCatching { muxerSink?.close() }
            runCatching { if (outFile.exists()) outFile.delete() }
            throw t
        } finally {
            runCatching { decoder?.stop() }
            runCatching { decoder?.release() }
            runCatching { decoderSurface?.release() }
            runCatching { surfaceTexture?.release() }
            runCatching { program?.release() }
            runCatching { lutProgram?.release() }
            if (oesTextureId != 0 && eglDisplay != EGL14.EGL_NO_DISPLAY) {
                runCatching { GLES30.glDeleteTextures(1, intArrayOf(oesTextureId), 0) }
            }
            if (eglDisplay != EGL14.EGL_NO_DISPLAY) {
                runCatching {
                    EGL14.eglMakeCurrent(eglDisplay, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
                }
                if (eglSurface != EGL14.EGL_NO_SURFACE) {
                    runCatching { EGL14.eglDestroySurface(eglDisplay, eglSurface) }
                }
                if (eglContext != EGL14.EGL_NO_CONTEXT) {
                    runCatching { EGL14.eglDestroyContext(eglDisplay, eglContext) }
                }
                runCatching { EGL14.eglTerminate(eglDisplay) }
            }
            runCatching { frameThread?.quitSafely() }
            runCatching { videoExtractor.release() }
            runCatching { audioExtractor?.release() }
        }
    }
}
