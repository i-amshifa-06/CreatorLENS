import CoreGraphics
import CoreImage
import CoreVideo
import Foundation
import Metal

struct NormalizedCropRect {
  let minU: Double
  let minV: Double
  let spanU: Double
  let spanV: Double
}

final class CropTransform {
  private let lock = NSLock()
  private var targetCenterX: Double = 0.5
  private var targetCenterY: Double = 0.5
  private var targetZoom: Double = 1.0
  private var targetAspectRatio: Double = 9.0 / 16.0

  private var smoothCenterX: Double = 0.5
  private var smoothCenterY: Double = 0.5
  private var smoothZoom: Double = 1.0

  private let ciContext: CIContext

  init(metalDevice: MTLDevice? = MTLCreateSystemDefaultDevice()) {
    if let dev = metalDevice {
      self.ciContext = CIContext(mtlDevice: dev)
    } else {
      self.ciContext = CIContext()
    }
  }

  func setTarget(centerX: Double, centerY: Double, zoom: Double, aspectRatio: Double) {
    lock.lock()
    targetCenterX = centerX
    targetCenterY = centerY
    targetZoom = zoom
    targetAspectRatio = aspectRatio
    lock.unlock()
  }

  func snapToTarget() {
    lock.lock()
    smoothCenterX = targetCenterX
    smoothCenterY = targetCenterY
    smoothZoom = targetZoom
    lock.unlock()
  }

  func stepAndComputeRect(sourceAspectRatio: Double, alpha: Double = 0.25) -> NormalizedCropRect {
    lock.lock()
    smoothCenterX += (targetCenterX - smoothCenterX) * alpha
    smoothCenterY += (targetCenterY - smoothCenterY) * alpha
    smoothZoom += (targetZoom - smoothZoom) * alpha
    let cx = smoothCenterX
    let cy = smoothCenterY
    let z = smoothZoom
    let targetAr = targetAspectRatio
    lock.unlock()

    return Self.computeRect(
      centerX: cx,
      centerY: cy,
      zoom: z,
      sourceAspectRatio: sourceAspectRatio,
      targetAspectRatio: targetAr
    )
  }

  static func computeRect(
    centerX: Double,
    centerY: Double,
    zoom: Double,
    sourceAspectRatio: Double,
    targetAspectRatio: Double
  ) -> NormalizedCropRect {
    let safeZoom = max(1.0, min(4.0, zoom))
    let safeSource = sourceAspectRatio <= 0 ? (16.0 / 9.0) : sourceAspectRatio
    let safeTarget = targetAspectRatio <= 0 ? (9.0 / 16.0) : targetAspectRatio

    var spanU: Double
    var spanV: Double
    if safeTarget <= safeSource {
      spanV = 1.0 / safeZoom
      spanU = (safeTarget / safeSource) / safeZoom
    } else {
      spanU = 1.0 / safeZoom
      spanV = (safeSource / safeTarget) / safeZoom
    }
    spanU = max(0.05, min(1.0, spanU))
    spanV = max(0.05, min(1.0, spanV))

    let halfU = spanU / 2.0
    let halfV = spanV / 2.0
    let clampedCx = max(halfU, min(1.0 - halfU, centerX))
    let clampedCy = max(halfV, min(1.0 - halfV, centerY))
    return NormalizedCropRect(
      minU: clampedCx - halfU,
      minV: clampedCy - halfV,
      spanU: spanU,
      spanV: spanV
    )
  }

  func renderCroppedPixelBuffer(
    source: CVPixelBuffer,
    into pool: CVPixelBufferPool?,
    targetWidth: Int,
    targetHeight: Int,
    rect: NormalizedCropRect
  ) -> CVPixelBuffer? {
    var outBuffer: CVPixelBuffer?
    if let pool = pool {
      CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &outBuffer)
    }
    if outBuffer == nil {
      let attrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: targetWidth,
        kCVPixelBufferHeightKey as String: targetHeight,
        kCVPixelBufferMetalCompatibilityKey as String: true,
      ]
      CVPixelBufferCreate(
        kCFAllocatorDefault,
        targetWidth,
        targetHeight,
        kCVPixelFormatType_32BGRA,
        attrs as CFDictionary,
        &outBuffer
      )
    }
    guard let destination = outBuffer else { return nil }

    let srcWidth = Double(CVPixelBufferGetWidth(source))
    let srcHeight = Double(CVPixelBufferGetHeight(source))
    let cropX = rect.minU * srcWidth
    let cropY = rect.minV * srcHeight
    let cropW = rect.spanU * srcWidth
    let cropH = rect.spanV * srcHeight

    let ciInput = CIImage(cvPixelBuffer: source)
      .cropped(to: CGRect(x: cropX, y: cropY, width: cropW, height: cropH))
      .transformed(by: CGAffineTransform(translationX: -cropX, y: -cropY))
    let scaleX = Double(targetWidth) / max(1.0, cropW)
    let scaleY = Double(targetHeight) / max(1.0, cropH)
    let scaled = ciInput.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

    ciContext.render(scaled, to: destination)
    return destination
  }
}
