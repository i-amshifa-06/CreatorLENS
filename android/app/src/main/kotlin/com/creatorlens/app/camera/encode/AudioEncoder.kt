package com.creatorlens.app.camera.encode

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaRecorder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.log10
import kotlin.math.sqrt

/**
 * Captures PCM audio via AudioRecord, encodes to AAC via MediaCodec, and
 * emits monotonic timestamps anchored to [sessionEpochNs] so audio and video
 * stay tightly synchronized.
 */
class AudioEncoder(
    private val sampleRate: Int,
    private val bitrateBps: Int,
    private val sessionEpochNs: Long,
    private val muxerSinks: List<MuxerSink>,
    private val onAudioLevelDb: (Double) -> Unit,
    private val onError: (Throwable) -> Unit,
) {
    private val channelConfig = AudioFormat.CHANNEL_IN_MONO
    private val channelCount = 1
    private val encoding = AudioFormat.ENCODING_PCM_16BIT

    private val minBufBytes = AudioRecord.getMinBufferSize(sampleRate, channelConfig, encoding)
        .coerceAtLeast(4096)
    private val readBufBytes = (minBufBytes * 2).coerceAtLeast(4096)

    @SuppressLint("MissingPermission")
    private val audioRecord = AudioRecord(
        MediaRecorder.AudioSource.CAMCORDER,
        sampleRate,
        channelConfig,
        encoding,
        readBufBytes,
    )

    private val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
    private val running = AtomicBoolean(false)
    @Volatile private var paused = false
    private var captureThread: Thread? = null
    private var drainThread: Thread? = null

    fun setPaused(paused: Boolean) {
        this.paused = paused
    }

    init {
        if (audioRecord.state != AudioRecord.STATE_INITIALIZED) {
            throw IllegalStateException("AudioRecord initialization failed for sampleRate=$sampleRate")
        }
        val format = MediaFormat.createAudioFormat(
            MediaFormat.MIMETYPE_AUDIO_AAC,
            sampleRate,
            channelCount,
        ).apply {
            setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
            setInteger(MediaFormat.KEY_BIT_RATE, bitrateBps)
            setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, readBufBytes)
        }
        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
    }

    fun start() {
        if (!running.compareAndSet(false, true)) return
        codec.start()
        audioRecord.startRecording()
        drainThread = Thread(::drainLoop, "CreatorLensAudioDrain").apply { start() }
        captureThread = Thread(::captureLoop, "CreatorLensAudioCapture").apply { start() }
    }

    fun stop() {
        if (!running.compareAndSet(true, false)) return
        try {
            captureThread?.join(2_000L)
        } catch (_: InterruptedException) {
        }
        try {
            drainThread?.join(2_000L)
        } catch (_: InterruptedException) {
        }
        captureThread = null
        drainThread = null

        try {
            audioRecord.stop()
        } catch (_: Throwable) {
        }
        try {
            audioRecord.release()
        } catch (_: Throwable) {
        }
        try {
            codec.stop()
        } catch (_: Throwable) {
        }
        try {
            codec.release()
        } catch (_: Throwable) {
        }
    }

    private fun captureLoop() {
        val pcmBuffer = ByteArray(2048)
        var basePtsUs = -1L
        var totalSamplesRead = 0L
        var lastLevelEmitNs = 0L

        try {
            while (running.get()) {
                val bytesRead = audioRecord.read(pcmBuffer, 0, pcmBuffer.size)
                if (bytesRead <= 0) continue
                if (paused) continue

                val nowNs = System.nanoTime()
                val samplesInChunk = bytesRead / 2L // 16-bit mono
                val chunkDurationUs = (samplesInChunk * 1_000_000L) / sampleRate

                if (basePtsUs < 0L) {
                    basePtsUs = ((nowNs - sessionEpochNs) / 1000L - chunkDurationUs).coerceAtLeast(0L)
                }
                val ptsUs = basePtsUs + (totalSamplesRead * 1_000_000L) / sampleRate
                totalSamplesRead += samplesInChunk

                if (nowNs - lastLevelEmitNs >= 100_000_000L) {
                    lastLevelEmitNs = nowNs
                    onAudioLevelDb(computeRmsDb(pcmBuffer, bytesRead))
                }

                val inIndex = codec.dequeueInputBuffer(10_000L)
                if (inIndex >= 0) {
                    val inputBuf = codec.getInputBuffer(inIndex) ?: continue
                    inputBuf.clear()
                    inputBuf.put(pcmBuffer, 0, bytesRead)
                    codec.queueInputBuffer(inIndex, 0, bytesRead, ptsUs, 0)
                }
            }

            // Signal EOS to audio codec
            val eosIndex = codec.dequeueInputBuffer(10_000L)
            if (eosIndex >= 0) {
                val eosPts = if (basePtsUs >= 0L) {
                    basePtsUs + (totalSamplesRead * 1_000_000L) / sampleRate
                } else {
                    0L
                }
                codec.queueInputBuffer(eosIndex, 0, 0, eosPts, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            }
        } catch (t: Throwable) {
            onError(t)
        }
    }

    private fun drainLoop() {
        val bufferInfo = MediaCodec.BufferInfo()
        try {
            while (true) {
                val outIndex = codec.dequeueOutputBuffer(bufferInfo, 10_000L)
                when {
                    outIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val fmt = codec.outputFormat
                        for (sink in muxerSinks) {
                            sink.setAudioFormat(fmt)
                        }
                    }
                    outIndex >= 0 -> {
                        val encodedData = codec.getOutputBuffer(outIndex)
                        if (encodedData != null) {
                            val isConfig = (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                            if (!isConfig && bufferInfo.size > 0) {
                                for (sink in muxerSinks) {
                                    encodedData.position(bufferInfo.offset)
                                    encodedData.limit(bufferInfo.offset + bufferInfo.size)
                                    sink.writeAudioSample(encodedData, bufferInfo)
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
                    break
                }
            }
        } catch (t: Throwable) {
            onError(t)
        }
    }

    private fun computeRmsDb(pcm: ByteArray, length: Int): Double {
        var sumSq = 0.0
        val sampleCount = length / 2
        if (sampleCount == 0) return -60.0
        var i = 0
        while (i + 1 < length) {
            val lo = pcm[i].toInt() and 0xFF
            val hi = pcm[i + 1].toInt()
            val sample = (hi shl 8) or lo
            val norm = sample / 32768.0
            sumSq += norm * norm
            i += 2
        }
        val rms = sqrt(sumSq / sampleCount)
        return if (rms <= 1e-6) -60.0 else (20.0 * log10(rms)).coerceIn(-60.0, 0.0)
    }
}
