package com.creatorlens.app.camera.encode

import android.media.MediaCodec
import android.media.MediaFormat
import android.util.Log
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.util.MediaFormatUtil
import androidx.media3.common.util.UnstableApi
import androidx.media3.muxer.BufferInfo
import androidx.media3.muxer.FragmentedMp4Muxer
import androidx.media3.muxer.Muxer
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.channels.Channels
import java.nio.channels.WritableByteChannel

/**
 * Thread-safe wrapper around Media3 FragmentedMp4Muxer so interrupted sessions
 * flush moof/mdat fragments periodically (~2s) and remain recoverable.
 */
@OptIn(UnstableApi::class)
class MuxerSink(
    private val outputFile: File,
    private val expectAudioTrack: Boolean,
) {
    private val lock = Any()
    private val fileStream: FileOutputStream
    private val outputChannel: WritableByteChannel
    private val muxer: FragmentedMp4Muxer

    private var videoTrack: Int? = null
    private var audioTrack: Int? = null
    private var closed = false

    private val pendingSamples = mutableListOf<PendingSample>()
    private var started = false

    private var firstVideoPtsUs: Long = -1L
    private var lastVideoPtsUs: Long = -1L

    private class PendingSample(
        val isVideo: Boolean,
        val data: ByteBuffer,
        val info: BufferInfo,
    )

    init {
        var stream: FileOutputStream? = null
        var channel: WritableByteChannel? = null
        try {
            stream = FileOutputStream(outputFile)
            channel = Channels.newChannel(stream)
            muxer = FragmentedMp4Muxer.Builder(channel)
                .setFragmentDurationMs(2_000L)
                .setSampleCopyingEnabled(true)
                .build()
            fileStream = stream
            outputChannel = channel
            Log.i(TAG, "MUXER_INITIALIZED file=${outputFile.name} expectAudio=$expectAudioTrack")
        } catch (t: Throwable) {
            Log.e(TAG, "MUXER_INIT_FAILED file=${outputFile.absolutePath}", t)
            try {
                channel?.close()
            } catch (_: Throwable) {
            }
            try {
                stream?.close()
            } catch (_: Throwable) {
            }
            try {
                if (outputFile.exists()) outputFile.delete()
            } catch (_: Throwable) {
            }
            throw t
        }
    }

    fun setVideoFormat(format: MediaFormat) {
        synchronized(lock) {
            if (closed || videoTrack != null) return
            val media3Format = MediaFormatUtil.createFormatFromMediaFormat(format)
            videoTrack = muxer.addTrack(media3Format)
            maybeFlushPendingLocked()
        }
    }

    fun setAudioFormat(format: MediaFormat) {
        synchronized(lock) {
            if (closed || audioTrack != null) return
            val media3Format = MediaFormatUtil.createFormatFromMediaFormat(format)
            audioTrack = muxer.addTrack(media3Format)
            maybeFlushPendingLocked()
        }
    }

    fun writeVideoSample(buffer: ByteBuffer, info: MediaCodec.BufferInfo) {
        synchronized(lock) {
            if (closed || info.size <= 0) return
            if (firstVideoPtsUs < 0L) firstVideoPtsUs = info.presentationTimeUs
            if (info.presentationTimeUs > lastVideoPtsUs) lastVideoPtsUs = info.presentationTimeUs

            val media3Info = toMedia3BufferInfo(info)
            if (!started) {
                pendingSamples.add(PendingSample(isVideo = true, data = copyBuffer(buffer, info), info = media3Info))
                return
            }
            val track = videoTrack ?: return
            val slice = sliceBuffer(buffer, info)
            muxer.writeSampleData(track, slice, media3Info)
        }
    }

    fun writeAudioSample(buffer: ByteBuffer, info: MediaCodec.BufferInfo) {
        synchronized(lock) {
            if (closed || info.size <= 0) return
            val media3Info = toMedia3BufferInfo(info)
            if (!started) {
                pendingSamples.add(PendingSample(isVideo = false, data = copyBuffer(buffer, info), info = media3Info))
                return
            }
            val track = audioTrack ?: return
            val slice = sliceBuffer(buffer, info)
            muxer.writeSampleData(track, slice, media3Info)
        }
    }

    fun durationMs(): Long {
        synchronized(lock) {
            if (firstVideoPtsUs < 0L || lastVideoPtsUs <= firstVideoPtsUs) return 0L
            return (lastVideoPtsUs - firstVideoPtsUs) / 1000L
        }
    }

    fun close() {
        synchronized(lock) {
            if (closed) return
            closed = true
            pendingSamples.clear()
            try {
                // FragmentedMp4Muxer.close() flushes final moof/mdat and closes outputChannel.
                muxer.close()
            } catch (t: Throwable) {
                Log.e(TAG, "MUXER_CLOSE_FAILED file=${outputFile.absolutePath}", t)
                try {
                    if (outputChannel.isOpen) {
                        outputChannel.close()
                    }
                } catch (_: Throwable) {
                }
                try {
                    fileStream.close()
                } catch (_: Throwable) {
                }
            }
        }
    }

    private fun maybeFlushPendingLocked() {
        val ready = videoTrack != null && (!expectAudioTrack || audioTrack != null)
        if (!ready || started) return
        started = true
        for (sample in pendingSamples) {
            val track = if (sample.isVideo) videoTrack else audioTrack
            if (track != null) {
                muxer.writeSampleData(track, sample.data, sample.info)
            }
        }
        pendingSamples.clear()
    }

    private fun toMedia3BufferInfo(src: MediaCodec.BufferInfo): BufferInfo {
        var flags = 0
        if ((src.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME) != 0) {
            flags = flags or C.BUFFER_FLAG_KEY_FRAME
        }
        if ((src.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
            flags = flags or C.BUFFER_FLAG_END_OF_STREAM
        }
        return BufferInfo(src.presentationTimeUs, src.size, flags)
    }

    private fun sliceBuffer(src: ByteBuffer, info: MediaCodec.BufferInfo): ByteBuffer {
        val dup = src.duplicate()
        dup.position(info.offset)
        dup.limit(info.offset + info.size)
        return dup.slice()
    }

    private fun copyBuffer(src: ByteBuffer, info: MediaCodec.BufferInfo): ByteBuffer {
        val dup = src.duplicate()
        dup.position(info.offset)
        dup.limit(info.offset + info.size)
        val copy = ByteBuffer.allocateDirect(info.size)
        copy.put(dup)
        copy.flip()
        return copy
    }

    companion object {
        private const val TAG = "CreatorLensMuxer"
    }
}
