package com.creatorlens.app.camera

import android.content.Context
import android.os.StatFs
import com.creatorlens.app.StorageStatus
import java.io.File

/**
 * Monitors available app-private/device storage and computes remaining recording time.
 */
object StorageEstimator {
    const val LOW_SPACE_BYTES: Long = 500L * 1024L * 1024L // 500 MB warning threshold
    const val CRITICAL_SPACE_BYTES: Long = 150L * 1024L * 1024L // 150 MB hard stop threshold

    fun computeStatus(availableBytes: Long, totalBitrateBps: Long): StorageStatus {
        val usable = (availableBytes - CRITICAL_SPACE_BYTES).coerceAtLeast(0L)
        val remainingSeconds = if (totalBitrateBps > 0L) {
            (usable * 8L) / totalBitrateBps
        } else {
            0L
        }
        return StorageStatus(
            availableBytes = availableBytes,
            estimatedRemainingSeconds = remainingSeconds,
            isLowSpace = availableBytes <= LOW_SPACE_BYTES,
            isCriticalSpace = availableBytes <= CRITICAL_SPACE_BYTES,
        )
    }
}

class StorageMonitor(private val context: Context) {
    fun recordingsDir(): File {
        return File(context.filesDir, "recordings").apply {
            if (!exists()) mkdirs()
        }
    }

    fun getStatus(totalBitrateBps: Long): StorageStatus {
        val stat = StatFs(recordingsDir().absolutePath)
        val availableBytes = stat.availableBytes
        return StorageEstimator.computeStatus(availableBytes, totalBitrateBps)
    }
}
