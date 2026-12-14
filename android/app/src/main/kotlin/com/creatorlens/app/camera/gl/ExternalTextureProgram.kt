package com.creatorlens.app.camera.gl

import android.opengl.GLES11Ext
import android.opengl.GLES30
import android.opengl.Matrix
import android.util.Log
import com.creatorlens.app.ColorLookConfig
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer

/**
 * Unified OpenGL ES 3.0 shader program for sampling an external OES camera texture,
 * applying live crop UV rects, non-destructive color grading + 3D LUTs,
 * Before/After split preview, and preview-only analysis overlays.
 */
class ExternalTextureProgram {
    private val programId: Int
    private val positionLoc: Int
    private val texCoordLoc: Int
    private val texMatrixLoc: Int
    private val mvpMatrixLoc: Int
    private val samplerLoc: Int
    private val lutSamplerLoc: Int
    private val mirrorLoc: Int
    private val displayRotationLoc: Int
    private val peakingLoc: Int
    private val zebrasLoc: Int
    private val zebraThresholdLoc: Int
    private val texelStepLoc: Int
    private val cropRectLoc: Int

    private val applyGradeLoc: Int
    private val exposureLoc: Int
    private val contrastLoc: Int
    private val saturationLoc: Int
    private val tempTintLoc: Int
    private val toneLoc: Int
    private val sharpnessLoc: Int
    private val hasLutLoc: Int
    private val lutIntensityLoc: Int
    private val splitPosLoc: Int
    private val fallbackLutTexId: Int

    private val vertexBuffer: FloatBuffer
    private val identityMvp = FloatArray(16).apply { Matrix.setIdentityM(this, 0) }

    init {
        val vs = compileShader(GLES30.GL_VERTEX_SHADER, VERTEX_SHADER)
        val fs = compileShader(GLES30.GL_FRAGMENT_SHADER, FRAGMENT_SHADER)
        programId = GLES30.glCreateProgram().also { prog ->
            GLES30.glAttachShader(prog, vs)
            GLES30.glAttachShader(prog, fs)
            GLES30.glLinkProgram(prog)
            val linkStatus = IntArray(1)
            GLES30.glGetProgramiv(prog, GLES30.GL_LINK_STATUS, linkStatus, 0)
            if (linkStatus[0] == 0) {
                val log = GLES30.glGetProgramInfoLog(prog)
                GLES30.glDeleteProgram(prog)
                throw IllegalStateException("GL program link failed: $log")
            }
        }
        GLES30.glDeleteShader(vs)
        GLES30.glDeleteShader(fs)

        positionLoc = GLES30.glGetAttribLocation(programId, "aPosition")
        texCoordLoc = GLES30.glGetAttribLocation(programId, "aTexCoord")
        texMatrixLoc = GLES30.glGetUniformLocation(programId, "uTexMatrix")
        mvpMatrixLoc = GLES30.glGetUniformLocation(programId, "uMvpMatrix")
        samplerLoc = GLES30.glGetUniformLocation(programId, "sTexture")
        lutSamplerLoc = GLES30.glGetUniformLocation(programId, "sLut3D")
        mirrorLoc = GLES30.glGetUniformLocation(programId, "uMirrorX")
        displayRotationLoc = GLES30.glGetUniformLocation(programId, "uDisplayRotationDeg")
        peakingLoc = GLES30.glGetUniformLocation(programId, "uFocusPeaking")
        zebrasLoc = GLES30.glGetUniformLocation(programId, "uZebras")
        zebraThresholdLoc = GLES30.glGetUniformLocation(programId, "uZebraThreshold")
        texelStepLoc = GLES30.glGetUniformLocation(programId, "uTexelStep")
        cropRectLoc = GLES30.glGetUniformLocation(programId, "uCropRect")

        applyGradeLoc = GLES30.glGetUniformLocation(programId, "uApplyGrade")
        exposureLoc = GLES30.glGetUniformLocation(programId, "uExposure")
        contrastLoc = GLES30.glGetUniformLocation(programId, "uContrast")
        saturationLoc = GLES30.glGetUniformLocation(programId, "uSaturation")
        tempTintLoc = GLES30.glGetUniformLocation(programId, "uTempTint")
        toneLoc = GLES30.glGetUniformLocation(programId, "uTone")
        sharpnessLoc = GLES30.glGetUniformLocation(programId, "uSharpness")
        hasLutLoc = GLES30.glGetUniformLocation(programId, "uHasLut")
        lutIntensityLoc = GLES30.glGetUniformLocation(programId, "uLutIntensity")
        splitPosLoc = GLES30.glGetUniformLocation(programId, "uSplitPos")
        fallbackLutTexId = createDummy3DLutTexture()

        vertexBuffer = ByteBuffer
            .allocateDirect(QUAD_VERTICES.size * 4)
            .order(ByteOrder.nativeOrder())
            .asFloatBuffer()
            .put(QUAD_VERTICES)
        vertexBuffer.position(0)
    }

    fun draw(
        oesTextureId: Int,
        texMatrix: FloatArray,
        displayRotationDeg: Int = 0,
        mirrorHorizontal: Boolean = false,
        focusPeaking: Boolean = false,
        zebras: Boolean = false,
        zebraThreshold: Float = 0.92f,
        viewportWidth: Int = 1280,
        viewportHeight: Int = 720,
        cropMinU: Float = 0f,
        cropMinV: Float = 0f,
        cropSpanU: Float = 1f,
        cropSpanV: Float = 1f,
        colorLook: ColorLookConfig? = null,
        lutTextureId: Int = 0,
        respectSplitPreview: Boolean = false,
    ) {
        GLES30.glUseProgram(programId)

        vertexBuffer.position(0)
        GLES30.glEnableVertexAttribArray(positionLoc)
        GLES30.glVertexAttribPointer(positionLoc, 2, GLES30.GL_FLOAT, false, 16, vertexBuffer)

        vertexBuffer.position(2)
        GLES30.glEnableVertexAttribArray(texCoordLoc)
        GLES30.glVertexAttribPointer(texCoordLoc, 2, GLES30.GL_FLOAT, false, 16, vertexBuffer)

        GLES30.glUniformMatrix4fv(mvpMatrixLoc, 1, false, identityMvp, 0)
        GLES30.glUniformMatrix4fv(texMatrixLoc, 1, false, texMatrix, 0)
        GLES30.glUniform1i(mirrorLoc, if (mirrorHorizontal) 1 else 0)
        GLES30.glUniform1i(displayRotationLoc, ((displayRotationDeg % 360) + 360) % 360)
        GLES30.glUniform1i(peakingLoc, if (focusPeaking) 1 else 0)
        GLES30.glUniform1i(zebrasLoc, if (zebras) 1 else 0)
        GLES30.glUniform1f(zebraThresholdLoc, zebraThreshold)
        GLES30.glUniform2f(
            texelStepLoc,
            1.0f / viewportWidth.coerceAtLeast(1),
            1.0f / viewportHeight.coerceAtLeast(1),
        )
        GLES30.glUniform4f(cropRectLoc, cropMinU, cropMinV, cropSpanU, cropSpanV)

        if (colorLook != null && hasEffectiveGrading(colorLook, lutTextureId)) {
            GLES30.glUniform1i(applyGradeLoc, 1)
            GLES30.glUniform1f(exposureLoc, colorLook.exposure.toFloat())
            GLES30.glUniform1f(contrastLoc, colorLook.contrast.toFloat())
            GLES30.glUniform1f(saturationLoc, colorLook.saturation.toFloat())
            GLES30.glUniform2f(
                tempTintLoc,
                colorLook.temperature.toFloat() / 100f,
                colorLook.tint.toFloat() / 100f,
            )
            GLES30.glUniform4f(
                toneLoc,
                colorLook.highlights.toFloat(),
                colorLook.shadows.toFloat(),
                colorLook.whites.toFloat(),
                colorLook.blacks.toFloat(),
            )
            GLES30.glUniform1f(sharpnessLoc, colorLook.sharpness.toFloat())
            GLES30.glUniform1i(hasLutLoc, if (lutTextureId != 0) 1 else 0)
            GLES30.glUniform1f(lutIntensityLoc, colorLook.lutIntensity.toFloat())
            GLES30.glUniform1f(
                splitPosLoc,
                if (respectSplitPreview) colorLook.splitPreviewPosition.toFloat() else 1.0f,
            )
        } else {
            GLES30.glUniform1i(applyGradeLoc, 0)
            GLES30.glUniform1i(hasLutLoc, 0)
            GLES30.glUniform1f(splitPosLoc, 1.0f)
        }

        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, oesTextureId)
        GLES30.glUniform1i(samplerLoc, 0)

        // Always bind sLut3D to texture unit 1 so it never collides with samplerExternalOES on unit 0
        // (colliding sampler target types on unit 0 triggers GL_INVALID_OPERATION 0x502 in glDrawArrays).
        GLES30.glActiveTexture(GLES30.GL_TEXTURE1)
        GLES30.glBindTexture(
            GLES30.GL_TEXTURE_3D,
            if (lutTextureId != 0) lutTextureId else fallbackLutTexId,
        )
        GLES30.glUniform1i(lutSamplerLoc, 1)

        GLES30.glDrawArrays(GLES30.GL_TRIANGLE_STRIP, 0, 4)
        val err = GLES30.glGetError()
        if (err != GLES30.GL_NO_ERROR) {
            Log.e(TAG, "GL_RENDER_ERROR after glDrawArrays: 0x${err.toString(16)}")
        }

        GLES30.glDisableVertexAttribArray(positionLoc)
        GLES30.glDisableVertexAttribArray(texCoordLoc)
        GLES30.glActiveTexture(GLES30.GL_TEXTURE1)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, 0)
        GLES30.glUseProgram(0)
        if (err != GLES30.GL_NO_ERROR) {
            throw IllegalStateException("GL draw failed with error 0x${err.toString(16)}")
        }
    }

    private fun hasEffectiveGrading(look: ColorLookConfig, lutTextureId: Int): Boolean {
        if (lutTextureId != 0 && kotlin.math.abs(look.lutIntensity) > 1e-4) return true
        return kotlin.math.abs(look.exposure) > 1e-4 ||
            kotlin.math.abs(look.contrast) > 1e-4 ||
            kotlin.math.abs(look.saturation) > 1e-4 ||
            kotlin.math.abs(look.temperature) > 1e-4 ||
            kotlin.math.abs(look.tint) > 1e-4 ||
            kotlin.math.abs(look.highlights) > 1e-4 ||
            kotlin.math.abs(look.shadows) > 1e-4 ||
            kotlin.math.abs(look.whites) > 1e-4 ||
            kotlin.math.abs(look.blacks) > 1e-4 ||
            look.sharpness > 0.01
    }

    private fun createDummy3DLutTexture(): Int {
        val ids = IntArray(1)
        GLES30.glGenTextures(1, ids, 0)
        val texId = ids[0]
        val buf = ByteBuffer.allocateDirect(4).order(ByteOrder.nativeOrder())
        buf.put(byteArrayOf(0, 0, 0, -1))
        buf.position(0)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, texId)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_NEAREST)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_NEAREST)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexParameteri(GLES30.GL_TEXTURE_3D, GLES30.GL_TEXTURE_WRAP_R, GLES30.GL_CLAMP_TO_EDGE)
        GLES30.glTexImage3D(
            GLES30.GL_TEXTURE_3D,
            0,
            GLES30.GL_RGBA8,
            1,
            1,
            1,
            0,
            GLES30.GL_RGBA,
            GLES30.GL_UNSIGNED_BYTE,
            buf,
        )
        GLES30.glBindTexture(GLES30.GL_TEXTURE_3D, 0)
        return texId
    }

    fun release() {
        if (fallbackLutTexId != 0) {
            GLES30.glDeleteTextures(1, intArrayOf(fallbackLutTexId), 0)
        }
        GLES30.glDeleteProgram(programId)
    }

    private fun compileShader(type: Int, source: String): Int {
        val shader = GLES30.glCreateShader(type)
        GLES30.glShaderSource(shader, source)
        GLES30.glCompileShader(shader)
        val compiled = IntArray(1)
        GLES30.glGetShaderiv(shader, GLES30.GL_COMPILE_STATUS, compiled, 0)
        if (compiled[0] == 0) {
            val log = GLES30.glGetShaderInfoLog(shader)
            GLES30.glDeleteShader(shader)
            throw IllegalStateException("GL shader compile failed: $log")
        }
        return shader
    }

    companion object {
        private const val TAG = "CreatorLensGL"

        private val QUAD_VERTICES = floatArrayOf(
            -1f, -1f, 0f, 0f,
            1f, -1f, 1f, 0f,
            -1f, 1f, 0f, 1f,
            1f, 1f, 1f, 1f,
        )

        private const val VERTEX_SHADER = """#version 300 es
layout(location = 0) in vec2 aPosition;
layout(location = 1) in vec2 aTexCoord;
uniform mat4 uMvpMatrix;
uniform mat4 uTexMatrix;
uniform int uMirrorX;
uniform int uDisplayRotationDeg;
uniform vec4 uCropRect;
out vec2 vTexCoord;
out vec2 vScreenUv;

vec2 rotateWorldToSurfaceUv(vec2 uv, int deg) {
    vec2 p = uv - vec2(0.5, 0.5);
    vec2 r = p;
    if (deg == 90) {
        r = vec2(p.y, -p.x);
    } else if (deg == 180) {
        r = vec2(-p.x, -p.y);
    } else if (deg == 270) {
        r = vec2(-p.y, p.x);
    }
    return r + vec2(0.5, 0.5);
}

void main() {
    gl_Position = uMvpMatrix * vec4(aPosition, 0.0, 1.0);
    vec2 uv = aTexCoord;
    vScreenUv = uv;
    if (uMirrorX == 1) {
        uv.x = 1.0 - uv.x;
    }
    vec2 worldUv = uCropRect.xy + uv * uCropRect.zw;
    vec2 surfaceUv = rotateWorldToSurfaceUv(worldUv, uDisplayRotationDeg);
    vTexCoord = (uTexMatrix * vec4(surfaceUv, 0.0, 1.0)).xy;
}
"""

        private const val FRAGMENT_SHADER = """#version 300 es
#extension GL_OES_EGL_image_external_essl3 : require
precision mediump float;
precision mediump sampler3D;
in vec2 vTexCoord;
in vec2 vScreenUv;
uniform samplerExternalOES sTexture;
uniform sampler3D sLut3D;
uniform int uFocusPeaking;
uniform int uZebras;
uniform float uZebraThreshold;
uniform vec2 uTexelStep;

uniform int uApplyGrade;
uniform float uExposure;
uniform float uContrast;
uniform float uSaturation;
uniform vec2 uTempTint;
uniform vec4 uTone; // highlights, shadows, whites, blacks
uniform float uSharpness;
uniform int uHasLut;
uniform float uLutIntensity;
uniform float uSplitPos;

out vec4 fragColor;

float luma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

vec3 applyGrade(vec3 c) {
    // Sharpness (unsharp mask via 4 neighbors)
    if (uSharpness > 0.01) {
        vec3 n = texture(sTexture, vTexCoord + vec2(0.0, uTexelStep.y)).rgb;
        vec3 s = texture(sTexture, vTexCoord - vec2(0.0, uTexelStep.y)).rgb;
        vec3 e = texture(sTexture, vTexCoord + vec2(uTexelStep.x, 0.0)).rgb;
        vec3 w = texture(sTexture, vTexCoord - vec2(uTexelStep.x, 0.0)).rgb;
        vec3 blur = 0.25 * (n + s + e + w);
        c = clamp(c + (c - blur) * (uSharpness * 1.4), 0.0, 1.0);
    }

    // Exposure
    c *= pow(2.0, uExposure);

    // Temperature & Tint
    c.r += uTempTint.x * 0.14;
    c.b -= uTempTint.x * 0.14;
    c.g -= uTempTint.y * 0.10;

    // Contrast
    c = (c - 0.5) * (1.0 + uContrast * 0.75) + 0.5;

    // Highlights / Shadows / Whites / Blacks
    float y = luma(clamp(c, 0.0, 1.0));
    float shadowMask = 1.0 - smoothstep(0.0, 0.5, y);
    float highlightMask = smoothstep(0.5, 1.0, y);
    c += uTone.y * 0.22 * shadowMask;
    c += uTone.x * 0.22 * highlightMask;
    c += uTone.z * 0.14 * smoothstep(0.75, 1.0, y);
    c += uTone.w * 0.14 * (1.0 - smoothstep(0.0, 0.25, y));

    // Saturation
    float lum = luma(c);
    c = mix(vec3(lum), c, 1.0 + uSaturation);
    c = clamp(c, 0.0, 1.0);

    // 3D LUT lookup
    if (uHasLut == 1) {
        vec3 lutColor = texture(sLut3D, c).rgb;
        c = mix(c, lutColor, clamp(uLutIntensity, 0.0, 1.0));
    }
    return c;
}

void main() {
    vec4 base = texture(sTexture, vTexCoord);
    vec3 color = base.rgb;

    if (uApplyGrade == 1 && vScreenUv.x <= uSplitPos) {
        color = applyGrade(color);
    }

    if (uFocusPeaking == 1) {
        float cL = luma(texture(sTexture, vTexCoord - vec2(uTexelStep.x, 0.0)).rgb);
        float cR = luma(texture(sTexture, vTexCoord + vec2(uTexelStep.x, 0.0)).rgb);
        float cU = luma(texture(sTexture, vTexCoord - vec2(0.0, uTexelStep.y)).rgb);
        float cD = luma(texture(sTexture, vTexCoord + vec2(0.0, uTexelStep.y)).rgb);
        float edge = abs(cR - cL) + abs(cD - cU);
        if (edge > 0.22) {
            color = mix(color, vec3(0.545, 0.361, 0.965), 0.85);
        }
    }

    if (uZebras == 1) {
        float y = luma(base.rgb);
        if (y >= uZebraThreshold) {
            float stripe = step(0.5, fract((gl_FragCoord.x + gl_FragCoord.y) * 0.08));
            color = mix(color, vec3(stripe), 0.7);
        }
    }

    fragColor = vec4(color, base.a);
}
"""
    }
}
