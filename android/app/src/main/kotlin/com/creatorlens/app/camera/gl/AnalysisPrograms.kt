package com.creatorlens.app.camera.gl

import android.opengl.GLES30
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Offscreen reduced-resolution (160x90) GPU analysis pass for live luma histogram
 * calculation. Uses a single pre-allocated FBO and ByteBuffer (zero per-frame allocations)
 * and runs only when histogram analysis is enabled.
 */
class AnalysisPrograms {
    companion object {
        const val ANALYSIS_WIDTH = 160
        const val ANALYSIS_HEIGHT = 90
        const val HISTOGRAM_BINS = 32
    }

    private var fboId: Int = 0
    private var fboTexId: Int = 0
    private val pixelBuffer: ByteBuffer = ByteBuffer
        .allocateDirect(ANALYSIS_WIDTH * ANALYSIS_HEIGHT * 4)
        .order(ByteOrder.nativeOrder())
    private val rawBins = IntArray(HISTOGRAM_BINS)
    private var initialized = false

    fun ensureInitialized() {
        if (initialized) return
        val textures = IntArray(1)
        GLES30.glGenTextures(1, textures, 0)
        fboTexId = textures[0]

        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, fboTexId)
        GLES30.glTexImage2D(
            GLES30.GL_TEXTURE_2D,
            0,
            GLES30.GL_RGBA8,
            ANALYSIS_WIDTH,
            ANALYSIS_HEIGHT,
            0,
            GLES30.GL_RGBA,
            GLES30.GL_UNSIGNED_BYTE,
            null,
        )
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)

        val fbos = IntArray(1)
        GLES30.glGenFramebuffers(1, fbos, 0)
        fboId = fbos[0]
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, fboId)
        GLES30.glFramebufferTexture2D(
            GLES30.GL_FRAMEBUFFER,
            GLES30.GL_COLOR_ATTACHMENT0,
            GLES30.GL_TEXTURE_2D,
            fboTexId,
            0,
        )
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, 0)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, 0)
        initialized = true
    }

    fun computeHistogram(
        oesTextureId: Int,
        texMatrix: FloatArray,
        program: ExternalTextureProgram,
    ): List<Double> {
        ensureInitialized()

        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, fboId)
        GLES30.glViewport(0, 0, ANALYSIS_WIDTH, ANALYSIS_HEIGHT)
        program.draw(oesTextureId = oesTextureId, texMatrix = texMatrix)

        pixelBuffer.position(0)
        GLES30.glReadPixels(
            0,
            0,
            ANALYSIS_WIDTH,
            ANALYSIS_HEIGHT,
            GLES30.GL_RGBA,
            GLES30.GL_UNSIGNED_BYTE,
            pixelBuffer,
        )
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, 0)

        rawBins.fill(0)
        val totalPixels = ANALYSIS_WIDTH * ANALYSIS_HEIGHT
        pixelBuffer.position(0)
        for (i in 0 until totalPixels) {
            val r = pixelBuffer.get().toInt() and 0xFF
            val g = pixelBuffer.get().toInt() and 0xFF
            val b = pixelBuffer.get().toInt() and 0xFF
            pixelBuffer.get() // alpha
            // Rec.709 integer luma approximation in 0..255
            val luma = ((54 * r + 183 * g + 19 * b) shr 8).coerceIn(0, 255)
            val bin = (luma * HISTOGRAM_BINS) / 256
            rawBins[bin.coerceIn(0, HISTOGRAM_BINS - 1)]++
        }

        val maxBin = rawBins.maxOrNull()?.coerceAtLeast(1) ?: 1
        return List(HISTOGRAM_BINS) { idx -> rawBins[idx].toDouble() / maxBin }
    }

    fun release() {
        if (!initialized) return
        if (fboId != 0) {
            GLES30.glDeleteFramebuffers(1, intArrayOf(fboId), 0)
            fboId = 0
        }
        if (fboTexId != 0) {
            GLES30.glDeleteTextures(1, intArrayOf(fboTexId), 0)
            fboTexId = 0
        }
        initialized = false
    }
}
