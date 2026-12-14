package com.creatorlens.app.camera.gl

import android.opengl.GLES30
import com.creatorlens.app.ColorLookConfig
import java.nio.ByteBuffer
import java.nio.ByteOrder

/**
 * Manages the OpenGL ES 3.0 3D LUT texture (GL_TEXTURE_3D) and color grading
 * parameters for live preview and optional recording bake-in.
 */
class LutProgram {
    private val lock = Any()
    private var lutTextureId: Int = 0
    private var currentLutSize: Int = 0
    private var pendingLutBytes: ByteArray? = null
    private var pendingLutSize: Int = 0
    private var lutDirty: Boolean = false
    @Volatile private var recordingLocked: Boolean = false

    @Volatile var activeLook: ColorLookConfig = ColorLookConfig(
        lookId = "natural",
        exposure = 0.0,
        contrast = 0.0,
        saturation = 0.0,
        temperature = 0.0,
        tint = 0.0,
        highlights = 0.0,
        shadows = 0.0,
        whites = 0.0,
        blacks = 0.0,
        sharpness = 0.0,
        lutIntensity = 1.0,
        splitPreviewPosition = 1.0,
        bakeIntoRecording = false,
        lutSize = 0L,
        lutRgbaBytes = null,
    )
        private set

    fun setRecordingLocked(locked: Boolean) {
        synchronized(lock) {
            recordingLocked = locked
        }
    }

    fun isRecordingLocked(): Boolean = recordingLocked

    fun updateLook(look: ColorLookConfig) {
        synchronized(lock) {
            if (recordingLocked) {
                throw IllegalStateException("Cannot change color look while recording is active")
            }
            activeLook = look
            val bytes = look.lutRgbaBytes
            val size = look.lutSize.toInt()
            if (bytes != null && size > 0 && bytes.size == size * size * size * 4) {
                pendingLutBytes = bytes
                pendingLutSize = size
                lutDirty = true
            } else if (size == 0) {
                pendingLutBytes = null
                pendingLutSize = 0
                lutDirty = true
            }
        }
    }

    /** Must be called on the GL thread before drawing. */
    fun syncTextureIfNeeded(): Int {
        val bytes: ByteArray?
        val size: Int
        synchronized(lock) {
            if (!lutDirty) {
                return if (currentLutSize > 0) lutTextureId else 0
            }
            lutDirty = false
            bytes = pendingLutBytes
            size = pendingLutSize
        }
        if (bytes == null || size <= 0) {
            currentLutSize = 0
            return 0
        }

        if (lutTextureId == 0) {
            val textures = IntArray(1)
            GLES30.glGenTextures(1, textures, 0)
            lutTextureId = textures[0]
        }

        val buffer = ByteBuffer.allocateDirect(bytes.size)
            .order(ByteOrder.nativeOrder())
            .put(bytes)
        buffer.position(0)

        GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, lutTextureId)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_R, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexImage3D(
            GLES30.GL_TEXTURE_3D,
            0,
            GLES30.GL_RGBA8,
            size,
            size,
            size,
            0,
            GLES30.GL_RGBA,
            GLES30.GL_UNSIGNED_BYTE,
            buffer,
        )
        GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
        currentLutSize = size
        return lutTextureId
    }

    fun release() {
        if (lutTextureId != 0) {
            GLES30.glDeleteTextures(1, intArrayOf(lutTextureId), 0)
            lutTextureId = 0
        }
        synchronized(lock) {
            currentLutSize = 0
            // Re-mark pending LUT dirty so a recreated GL context (camera flip / resume) re-uploads it.
            lutDirty = pendingLutBytes != null && pendingLutSize > 0
            recordingLocked = false
        }
    }
}
