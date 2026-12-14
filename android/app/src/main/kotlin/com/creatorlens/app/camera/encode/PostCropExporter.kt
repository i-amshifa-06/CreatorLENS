package com.creatorlens.app.camera.encode

import android.content.Context
import android.media.MediaFormat
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Crop
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.Effects
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import com.creatorlens.app.PostExportRequest
import com.creatorlens.app.RecordedFileOutput
import com.creatorlens.app.VideoCodecType
import com.creatorlens.app.camera.StorageMonitor
import com.creatorlens.app.camera.gl.CropMath
import com.creatorlens.app.gallery.MediaStoreSaver
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.File
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Tier C post-stop generator using Media3 Transformer first, with automatic
 * fallback to HardwareGlTranscoder (MediaExtractor + MediaCodec + GLES + MuxerSink)
 * when fragmented MP4 asset loading or Mali GPU memory limits fail on-device.
 */
@OptIn(UnstableApi::class)
class PostCropExporter(
    private val context: Context,
    private val storageMonitor: StorageMonitor,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile private var activeTransformer: Transformer? = null
    @Volatile private var activeProgressRunnable: Runnable? = null
    @Volatile private var cancelled = false

    fun cancel() {
        cancelled = true
        mainHandler.post {
            activeProgressRunnable?.let { mainHandler.removeCallbacks(it) }
            activeProgressRunnable = null
            activeTransformer?.cancel()
            activeTransformer = null
        }
    }

    suspend fun export(
        request: PostExportRequest,
        onProgress: (Double) -> Unit,
    ): RecordedFileOutput {
        cancelled = false
        val outFile = File(
            storageMonitor.recordingsDir(),
            "creatorlens_${request.sessionId}_portrait.mp4",
        )
        if (outFile.exists()) outFile.delete()

        val cropRect = CropMath.computeRect(
            centerX = request.crop.centerX,
            centerY = request.crop.centerY,
            zoom = request.crop.zoom,
            sourceAspectRatio = 16.0 / 9.0,
            targetAspectRatio = request.crop.targetAspectRatio,
        )
        // Media3 Crop uses Normalized Device Coordinates [-1, 1]
        val leftNdc = (cropRect.minU * 2f - 1f).coerceIn(-1f, 1f)
        val rightNdc = (cropRect.minU + cropRect.spanU) * 2f - 1f
        val bottomNdc = (cropRect.minV * 2f - 1f).coerceIn(-1f, 1f)
        val topNdc = ((cropRect.minV + cropRect.spanV) * 2f - 1f).coerceIn(-1f, 1f)

        val videoEffects = listOf(
            Crop(leftNdc, rightNdc.coerceIn(-1f, 1f), bottomNdc, topNdc),
            Presentation.createForWidthAndHeight(
                request.targetWidth.toInt(),
                request.targetHeight.toInt(),
                Presentation.LAYOUT_SCALE_TO_FIT,
            ),
        )
        val mediaItem = MediaItem.fromUri(Uri.fromFile(File(request.sourceFilePath)))
        val editedItem = EditedMediaItem.Builder(mediaItem)
            .setEffects(Effects(emptyList(), videoEffects))
            .build()

        val videoMime = when (request.codec) {
            VideoCodecType.HEVC -> MimeTypes.VIDEO_H265
            VideoCodecType.H264 -> MimeTypes.VIDEO_H264
        }

        Log.i(
            TAG,
            "POST_EXPORT_START session=${request.sessionId} src=${request.sourceFilePath} out=${outFile.absolutePath} target=${request.targetWidth}x${request.targetHeight} crop=($leftNdc,$rightNdc,$bottomNdc,$topNdc) codec=${request.codec}",
        )
        val durationMs: Long = try {
            val exportResult = suspendCancellableCoroutine<ExportResult> { cont ->
                mainHandler.post {
                    if (cancelled) {
                        cont.resumeWithException(IllegalStateException("Tier C export cancelled"))
                        return@post
                    }
                    val transformer = Transformer.Builder(context)
                        .setVideoMimeType(videoMime)
                        .setMaxDelayBetweenMuxerSamplesMs(3_000L)
                        .addListener(object : Transformer.Listener {
                            override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                                Log.i(TAG, "POST_EXPORT_COMPLETED session=${request.sessionId} durationMs=${exportResult.durationMs} size=${outFile.length()}")
                                cleanupProgressPoll()
                                activeTransformer = null
                                if (cont.isActive) cont.resume(exportResult)
                            }

                            override fun onError(
                                composition: Composition,
                                exportResult: ExportResult,
                                exportException: ExportException,
                            ) {
                                Log.w(
                                    TAG,
                                    "POST_EXPORT_TRANSFORMER_FAILED session=${request.sessionId} code=${exportException.errorCodeName}; falling back to HardwareGlTranscoder",
                                    exportException,
                                )
                                cleanupProgressPoll()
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
                            val state = t.getProgress(holder)
                            if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                                onProgress((holder.progress / 100.0).coerceIn(0.0, 1.0))
                            }
                            mainHandler.postDelayed(this, 200L)
                        }
                    }
                    activeProgressRunnable = poll
                    mainHandler.postDelayed(poll, 200L)
                    transformer.start(editedItem, outFile.absolutePath)
                }
            }
            exportResult.durationMs.coerceAtLeast(0L)
        } catch (t: Throwable) {
            if (cancelled) throw t
            withContext(Dispatchers.IO) {
                HardwareGlTranscoder.transcode(
                    sourceFile = File(request.sourceFilePath),
                    outFile = outFile,
                    targetWidth = request.targetWidth.toInt(),
                    targetHeight = request.targetHeight.toInt(),
                    videoBitrateBps = request.videoBitrateBps.toInt(),
                    videoMime = when (request.codec) {
                        VideoCodecType.HEVC -> MediaFormat.MIMETYPE_VIDEO_HEVC
                        VideoCodecType.H264 -> MediaFormat.MIMETYPE_VIDEO_AVC
                    },
                    cropRect = cropRect,
                    colorLook = null,
                    isCancelled = { cancelled },
                    onProgress = onProgress,
                )
            }
        }

        val size = if (outFile.exists()) outFile.length() else 0L
        var galleryUri: String? = null
        var saved = false
        if (request.saveToGallery && size > 0L) {
            galleryUri = MediaStoreSaver.saveVideoToGallery(
                context = context,
                sourceFile = outFile,
                displayName = "CreatorLENS_${request.sessionId}_portrait.mp4",
            )
            saved = true
        }

        return RecordedFileOutput(
            role = "portrait",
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

    private fun cleanupProgressPoll() {
        activeProgressRunnable?.let { mainHandler.removeCallbacks(it) }
        activeProgressRunnable = null
    }

    companion object {
        private const val TAG = "CreatorLensPostCrop"
    }
}
