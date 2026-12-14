package com.creatorlens.app.camera.encode

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.util.Log
import android.view.Surface
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

/**
 * Hardware MediaCodec Surface video encoder (H.264 / HEVC).
 * Invokes [onFirstFrameAccepted] only after MediaCodec emits its first real encoded frame.
 */
class VideoEncoder(
    val width: Int,
    val height: Int,
    val fps: Int,
    val bitrateBps: Int,
    val mimeType: String,
    private val muxerSink: MuxerSink,
    private val onFirstFrameAccepted: () -> Unit,
    private val onError: (Throwable) -> Unit,
) {
    private val codec: MediaCodec = MediaCodec.createEncoderByType(mimeType)
    val inputSurface: Surface

    private val running = AtomicBoolean(false)
    private val firstFrameSignaled = AtomicBoolean(false)
    private val encodedFrameCount = AtomicLong(0L)
    @Volatile private var firstPtsUs: Long = -1L
    @Volatile private var lastPtsUs: Long = -1L
    private var drainThread: Thread? = null

    fun measuredFps(): Double {
        val count = encodedFrameCount.get()
        val spanUs = lastPtsUs - firstPtsUs
        if (count < 2L || spanUs <= 0L) return fps.toDouble()
        return (count - 1L) * 1_000_000.0 / spanUs.toDouble()
    }

    init {
        val format = MediaFormat.createVideoFormat(mimeType, width, height).apply {
            setInteger(
                MediaFormat.KEY_COLOR_FORMAT,
                MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface,
            )
            setInteger(MediaFormat.KEY_BIT_RATE, bitrateBps)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        inputSurface = codec.createInputSurface()
    }

    fun start() {
        if (!running.compareAndSet(false, true)) return
        codec.start()
        drainThread = Thread({ drainLoop(signalEos = false) }, "CreatorLensVideoEnc").apply {
            start()
        }
    }

    fun stop() {
        if (!running.compareAndSet(true, false)) return
        try {
            codec.signalEndOfInputStream()
        } catch (_: Throwable) {
        }
        try {
            drainThread?.join(3_000L)
        } catch (_: InterruptedException) {
        }
        drainThread = null
        try {
            codec.stop()
        } catch (_: Throwable) {
        }
        try {
            codec.release()
        } catch (_: Throwable) {
        }
        try {
            inputSurface.release()
        } catch (_: Throwable) {
        }
        Log.i(
            "CreatorLensEnc",
            "VIDEO_ENCODER_STOPPED ${width}x$height frames=${encodedFrameCount.get()} measuredFps=${"%.2f".format(measuredFps())}",
        )
    }

    private fun drainLoop(signalEos: Boolean) {
        val bufferInfo = MediaCodec.BufferInfo()
        try {
            while (true) {
                val timeoutUs = if (running.get() && !signalEos) 10_000L else 10_000L
                val outIndex = codec.dequeueOutputBuffer(bufferInfo, timeoutUs)
                when {
                    outIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                        if (!running.get()) {
                            // Continue briefly until EOS arrives after signalEndOfInputStream.
                            continue
                        }
                    }
                    outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        muxerSink.setVideoFormat(codec.outputFormat)
                    }
                    outIndex >= 0 -> {
                        val encodedData = codec.getOutputBuffer(outIndex)
                        if (encodedData != null) {
                            val isConfig = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                            if (!isConfig && bufferInfo.size > 0) {
                                encodedData.position(bufferInfo.offset)
                                encodedData.limit(infoLimit(bufferInfo))
                                muxerSink.writeVideoSample(encodedData, bufferInfo)
                                val frameIdx = encodedFrameCount.incrementAndGet()
                                if (firstPtsUs < 0L || bufferInfo.presentationTimeUs < firstPtsUs) {
                                    firstPtsUs = bufferInfo.presentationTimeUs
                                }
                                if (bufferInfo.presentationTimeUs > lastPtsUs) {
                                    lastPtsUs = bufferInfo.presentationTimeUs
                                }
                                if (firstFrameSignaled.compareAndSet(false, true)) {
                                    onFirstFrameAccepted()
                                }
                                if (frameIdx == 1L) {
                                    Log.i("CreatorLensEnc", "FIRST_ENCODED_FRAME ${width}x$height ptsUs=${bufferInfo.presentationTimeUs}")
                                }
                            }
                        }
                        codec.releaseOutputBuffer(outIndex, false)
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            break
                        }
                    }
                }
                if (!running.get() && outIndex == MediaCodec.INFO_TRY_AGAIN_LATER) {
                    // Safety exit if EOS never arrives.
                    break
                }
            }
        } catch (t: Throwable) {
            onError(t)
        }
    }

    private fun infoLimit(info: MediaCodec.BufferInfo): Int = info.offset + info.size
}
