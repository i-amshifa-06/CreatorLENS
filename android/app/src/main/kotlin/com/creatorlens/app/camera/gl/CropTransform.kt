package com.creatorlens.app.camera.gl

/**
 * Computes normalized UV crop windows [minU, minV, spanU, spanV] matching
 * Dart CropMath and smooths live drag/zoom transitions per frame.
 */
object CropMath {
    data class CropRect(
        val minU: Float,
        val minV: Float,
        val spanU: Float,
        val spanV: Float,
        val clampedCenterX: Float,
        val clampedCenterY: Float,
    )

    fun computeRect(
        centerX: Double,
        centerY: Double,
        zoom: Double,
        sourceAspectRatio: Double,
        targetAspectRatio: Double,
    ): CropRect {
        val safeZoom = zoom.coerceIn(1.0, 4.0)
        val safeSource = if (sourceAspectRatio <= 0.0) 16.0 / 9.0 else sourceAspectRatio
        val safeTarget = if (targetAspectRatio <= 0.0) 9.0 / 16.0 else targetAspectRatio

        var spanU: Double
        var spanV: Double
        if (safeTarget <= safeSource) {
            spanV = 1.0 / safeZoom
            spanU = (safeTarget / safeSource) / safeZoom
        } else {
            spanU = 1.0 / safeZoom
            spanV = (safeSource / safeTarget) / safeZoom
        }

        spanU = spanU.coerceIn(0.05, 1.0)
        spanV = spanV.coerceIn(0.05, 1.0)

        val halfU = spanU / 2.0
        val halfV = spanV / 2.0
        val clampedCx = centerX.coerceIn(halfU, 1.0 - halfU)
        val clampedCy = centerY.coerceIn(halfV, 1.0 - halfV)

        return CropRect(
            minU = (clampedCx - halfU).toFloat(),
            minV = (clampedCy - halfV).toFloat(),
            spanU = spanU.toFloat(),
            spanV = spanV.toFloat(),
            clampedCenterX = clampedCx.toFloat(),
            clampedCenterY = clampedCy.toFloat(),
        )
    }
}

class CropTransform {
    @Volatile private var targetCenterX: Double = 0.5
    @Volatile private var targetCenterY: Double = 0.5
    @Volatile private var targetZoom: Double = 1.0
    @Volatile private var targetAspectRatio: Double = 9.0 / 16.0

    private var smoothCenterX: Double = 0.5
    private var smoothCenterY: Double = 0.5
    private var smoothZoom: Double = 1.0

    fun setTarget(centerX: Double, centerY: Double, zoom: Double, aspectRatio: Double) {
        targetCenterX = centerX
        targetCenterY = centerY
        targetZoom = zoom
        targetAspectRatio = aspectRatio
    }

    fun snapToTarget() {
        smoothCenterX = targetCenterX
        smoothCenterY = targetCenterY
        smoothZoom = targetZoom
    }

    fun stepAndComputeRect(sourceAspectRatio: Double, alpha: Double = 0.25): CropMath.CropRect {
        smoothCenterX += (targetCenterX - smoothCenterX) * alpha
        smoothCenterY += (targetCenterY - smoothCenterY) * alpha
        smoothZoom += (targetZoom - smoothZoom) * alpha
        return CropMath.computeRect(
            centerX = smoothCenterX,
            centerY = smoothCenterY,
            zoom = smoothZoom,
            sourceAspectRatio = sourceAspectRatio,
            targetAspectRatio = targetAspectRatio,
        )
    }
}
