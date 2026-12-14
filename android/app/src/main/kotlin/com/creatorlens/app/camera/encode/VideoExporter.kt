package com.creatorlens.app.camera.encode

import android.content.Context
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import com.creatorlens.app.ExportVideoRequest
import com.creatorlens.app.RecordedFileOutput
import com.creatorlens.app.VideoCodecType
import com.creatorlens.app.VideoFileInspection
import com.creatorlens.app.camera.StorageMonitor
import com.creatorlens.app.gallery.MediaStoreSaver
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

@OptIn(UnstableApi::class)
class VideoExporter(
    private val context: Context,
    private val storageMonitor: StorageMonitor,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile private var activeTransformer: Transformer? = null
    @Volatile private var activePoll: Runnable? = null
    @Volatile private var cancelled = false

    fun inspect(filePath: String): VideoFileInspection {
        val file = File(filePath)
        if (!file.exists() || file.length() <= 0L) {
            return VideoFileInspection(
                filePath = filePath,
                exists = file.exists(),
                isPlayable = false,
                width = 0L,
                height = 0L,
                durationMs = 0L,
                fileSizeBytes = 0L,
            )
        }
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(file.absolutePath)
            val w = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toLongOrNull() ?: 0L
            val h = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toLongOrNull() ?: 0L
            val dur = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
            VideoFileInspection(
                filePath = filePath,
                exists = true,
                isPlayable = w > 0L && h > 0L && dur > 0L,
                width = w,
                height = h,
                durationMs = dur,
                fileSizeBytes = file.length(),
            )
        } catch (_: Throwable) {
            VideoFileInspection(
                filePath = filePath,
                exists = true,
                isPlayable = false,
                width = 0L,
                height = 0L,
                durationMs = 0L,
                fileSizeBytes = file.length(),
            )
        } finally {
            try {
                retriever.release()
            } catch (_: Throwable) {
            }
        }
    }

    fun cancel() {
        cancelled = true
        mainHandler.post {
            activePoll?.let { mainHandler.removeCallbacks(it) }
            activePoll = null
            activeTransformer?.cancel()
            activeTransformer = null
        }
    }

    suspend fun export(
        request: ExportVideoRequest,
        onProgress: (Double) -> Unit,
    ): RecordedFileOutput {
        cancelled = false
        val srcFile = File(request.sourceFilePath)
        require(srcFile.exists() && srcFile.length() > 0L) {
            "Source video file not found: ${request.sourceFilePath}"
        }
        val outFile = File(storageMonitor.recordingsDir(), request.outputFileName)
        if (outFile.exists()) outFile.delete()

        if (request.copyBitExact && !request.applyLook) {
            withContext(Dispatchers.IO) {
                FileInputStream(srcFile).use { input ->
                    FileOutputStream(outFile).use { output ->
                        input.copyTo(output, bufferSize = 64 * 1024)
                    }
                }
            }
            onProgress(1.0)
            val info = inspect(outFile.absolutePath)
            var galleryUri: String? = null
            var saved = false
            if (request.saveToGallery && info.fileSizeBytes > 0L) {
                galleryUri = MediaStoreSaver.saveVideoToGallery(context, outFile, request.outputFileName)
                saved = true
            }
            return RecordedFileOutput(
                role = "export",
                filePath = outFile.absolutePath,
                galleryUri = galleryUri,
                width = info.width,
                height = info.height,
                durationMs = info.durationMs,
                fileSizeBytes = info.fileSizeBytes,
                codec = request.codec,
                savedToGallery = saved,
            )
        }

        if (request.applyLook) {
            val srcInfo = inspect(srcFile.absolutePath)
            val tgtW = if (request.targetWidth > 0L) request.targetWidth.toInt() else srcInfo.width.toInt().coerceAtLeast(608)
            val tgtH = if (request.targetHeight > 0L) request.targetHeight.toInt() else srcInfo.height.toInt().coerceAtLeast(1080)
            val durationMs = withContext(Dispatchers.IO) {
                HardwareGlTranscoder.transcode(
                    sourceFile = srcFile,
                    outFile = outFile,
                    targetWidth = tgtW,
                    targetHeight = tgtH,
                    videoBitrateBps = request.videoBitrateBps.toInt(),
                    videoMime = when (request.codec) {
                        VideoCodecType.HEVC -> MediaFormat.MIMETYPE_VIDEO_HEVC
                        VideoCodecType.H264 -> MediaFormat.MIMETYPE_VIDEO_AVC
                    },
                    cropRect = null,
                    colorLook = request.look,
                    isCancelled = { cancelled },
                    onProgress = onProgress,
                )
            }
            val size = if (outFile.exists()) outFile.length() else 0L
            var galleryUri: String? = null
            var saved = false
            if (request.saveToGallery && size > 0L) {
                galleryUri = MediaStoreSaver.saveVideoToGallery(context, outFile, request.outputFileName)
                saved = true
            }
            return RecordedFileOutput(
                role = "export",
                filePath = outFile.absolutePath,
                galleryUri = galleryUri,
                width = tgtW.toLong(),
                height = tgtH.toLong(),
                durationMs = durationMs,
                fileSizeBytes = size,
                codec = request.codec,
                savedToGallery = saved,
            )
        }

        val effectsList = buildList {
            if (request.targetWidth > 0 && request.targetHeight > 0) {
                add(
                    Presentation.createForWidthAndHeight(
                        request.targetWidth.toInt(),
                        request.targetHeight.toInt(),
                        Presentation.LAYOUT_SCALE_TO_FIT,
                    ),
                )
            }
        }

        val edited = EditedMediaItem.Builder(MediaItem.fromUri(Uri.fromFile(srcFile)))
            .setEffects(Effects(emptyList(), effectsList))
            .build()
        val mime = when (request.codec) {
            VideoCodecType.HEVC -> MimeTypes.VIDEO_H265
            VideoCodecType.H264 -> MimeTypes.VIDEO_H264
        }

        val durationMs: Long = try {
            val result = suspendCancellableCoroutine<ExportResult> { cont ->
                mainHandler.post {
                    if (cancelled) {
                        cont.resumeWithException(IllegalStateException("Export cancelled"))
                        return@post
                    }
                    val transformer = Transformer.Builder(context)
                        .setVideoMimeType(mime)
                        .setMaxDelayBetweenMuxerSamplesMs(3_000L)
                        .addListener(object : Transformer.Listener {
                            override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                                cleanupPoll()
                                activeTransformer = null
                                if (cont.isActive) cont.resume(exportResult)
                            }

                            override fun onError(
                                composition: Composition,
                                exportResult: ExportResult,
                                exportException: ExportException,
                            ) {
                                Log.w(
                                    "CreatorLensVideoExport",
                                    "Transformer export failed (${exportException.errorCodeName}); falling back to HardwareGlTranscoder",
                                    exportException,
                                )
                                cleanupPoll()
                                activeTransformer = null
                                if (cont.isActive) cont.resumeWithException(exportException)
                            }
                        })
                        .build()

                    activeTransformer = transformer
                    val holder = ProgressHolder()
                    val poll = object : Runnable {
                        override fun run() {
                            val t = activeTransformer ?: return
                            if (t.getProgress(holder) == Transformer.PROGRESS_STATE_AVAILABLE) {
                                onProgress((holder.progress / 100.0).coerceIn(0.0, 1.0))
                            }
                            mainHandler.postDelayed(this, 200L)
                        }
                    }
                    activePoll = poll
                    mainHandler.postDelayed(poll, 200L)
                    transformer.start(edited, outFile.absolutePath)
                }
            }
            result.durationMs.coerceAtLeast(0L)
        } catch (t: Throwable) {
            if (cancelled) throw t
            val srcInfo = inspect(srcFile.absolutePath)
            val tgtW = if (request.targetWidth > 0L) request.targetWidth.toInt() else srcInfo.width.toInt().coerceAtLeast(608)
            val tgtH = if (request.targetHeight > 0L) request.targetHeight.toInt() else srcInfo.height.toInt().coerceAtLeast(1080)
            withContext(Dispatchers.IO) {
                HardwareGlTranscoder.transcode(
                    sourceFile = srcFile,
                    outFile = outFile,
                    targetWidth = tgtW,
                    targetHeight = tgtH,
                    videoBitrateBps = request.videoBitrateBps.toInt(),
                    videoMime = when (request.codec) {
                        VideoCodecType.HEVC -> MediaFormat.MIMETYPE_VIDEO_HEVC
                        VideoCodecType.H264 -> MediaFormat.MIMETYPE_VIDEO_AVC
                    },
                    cropRect = null,
                    colorLook = if (request.applyLook) request.look else null,
                    isCancelled = { cancelled },
                    onProgress = onProgress,
                )
            }
        }

        val size = if (outFile.exists()) outFile.length() else 0L
        var galleryUri: String? = null
        var saved = false
        if (request.saveToGallery && size > 0L) {
            galleryUri = MediaStoreSaver.saveVideoToGallery(context, outFile, request.outputFileName)
            saved = true
        }
        return RecordedFileOutput(
            role = "export",
            filePath = outFile.absolutePath,
            galleryUri = galleryUri,
            width = request.targetWidth,
            height = request.targetHeight,
            durationMs = durationMs,
            fileSizeBytes = size,
            codec = request.codec,
            savedToGallery = saved,
        )
    }

    private fun cleanupPoll() {
        activePoll?.let { mainHandler.removeCallbacks(it) }
        activePoll = null
    }
}
