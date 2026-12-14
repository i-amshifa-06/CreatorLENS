import AVFoundation
import CoreImage
import Foundation

final class VideoExporter {
  private var cancelled = false

  func inspect(filePath: String) -> VideoFileInspection {
    let url = URL(fileURLWithPath: filePath)
    let exists = FileManager.default.fileExists(atPath: filePath)
    guard exists else {
      return VideoFileInspection(
        filePath: filePath,
        exists: false,
        isPlayable: false,
        width: 0,
        height: 0,
        durationMs: 0,
        fileSizeBytes: 0
      )
    }
    let attrs = try? FileManager.default.attributesOfItem(atPath: filePath)
    let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
    let asset = AVURLAsset(url: url)
    let track = asset.tracks(withMediaType: .video).first
    let natural = track?.naturalSize ?? .zero
    let durMs = Int64(CMTimeGetSeconds(asset.duration) * 1000.0)
    return VideoFileInspection(
      filePath: filePath,
      exists: true,
      isPlayable: asset.isPlayable && size > 0 && durMs > 0,
      width: Int64(abs(natural.width)),
      height: Int64(abs(natural.height)),
      durationMs: max(0, durMs),
      fileSizeBytes: size
    )
  }

  func cancel() {
    cancelled = true
  }

  func export(
    request: ExportVideoRequest,
    onProgress: @escaping (Double) -> Void
  ) async throws -> RecordedFileOutput {
    cancelled = false
    let srcUrl = URL(fileURLWithPath: request.sourceFilePath)
    let outUrl = srcUrl.deletingLastPathComponent().appendingPathComponent(request.outputFileName)
    if FileManager.default.fileExists(atPath: outUrl.path) {
      try FileManager.default.removeItem(at: outUrl)
    }

    if request.copyBitExact && !request.applyLook {
      try FileManager.default.copyItem(at: srcUrl, to: outUrl)
      onProgress(1.0)
      let info = inspect(filePath: outUrl.path)
      var galleryId: String?
      var saved = false
      if request.saveToGallery && info.fileSizeBytes > 0 {
        galleryId = try? await PhotoLibrarySaver.saveVideoToPhotos(fileUrl: outUrl)
        saved = galleryId != nil
      }
      return RecordedFileOutput(
        role: "export",
        filePath: outUrl.path,
        galleryUri: galleryId,
        width: info.width,
        height: info.height,
        durationMs: info.durationMs,
        fileSizeBytes: info.fileSizeBytes,
        codec: request.codec,
        savedToGallery: saved
      )
    }

    let asset = AVURLAsset(url: srcUrl)
    let preset = request.targetWidth >= 3840 ? AVAssetExportPreset3840x2160 : AVAssetExportPreset1920x1080
    guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
      throw PigeonError(code: "EXPORT_UNAVAILABLE", message: "Unable to create AVAssetExportSession", details: nil)
    }
    if request.applyLook {
      let exportPipeline = LutPipeline()
      try? exportPipeline.updateLook(request.look)
      if exportPipeline.currentLook != nil {
        let comp = AVMutableVideoComposition(asset: asset) { req in
          let ci = req.sourceImage.clampedToExtent()
          let exp = ci.applyingFilter("CIExposureAdjust", parameters: [kCIInputEVKey: request.look.exposure])
          let satCon = exp.applyingFilter("CIColorControls", parameters: [
            kCIInputContrastKey: 1.0 + request.look.contrast * 0.75,
            kCIInputSaturationKey: 1.0 + request.look.saturation,
          ])
          var graded = satCon
          if let cubeData = request.look.lutRgbaBytes?.data, request.look.lutSize > 0 {
            let dim = Int(request.look.lutSize)
            if cubeData.count == dim * dim * dim * 4 {
              var floats = [Float](repeating: 0, count: cubeData.count)
              cubeData.withUnsafeBytes { raw in
                let bytes = raw.bindMemory(to: UInt8.self)
                for i in 0..<cubeData.count {
                  floats[i] = Float(bytes[i]) / 255.0
                }
              }
              let floatData = floats.withUnsafeBufferPointer { Data(buffer: $0) }
              let lutImg = satCon.applyingFilter("CIColorCubeWithColorSpace", parameters: [
                "inputCubeDimension": dim,
                "inputCubeData": floatData,
                "inputColorSpace": CGColorSpaceCreateDeviceRGB(),
              ])
              let alpha = CGFloat(min(1.0, max(0.0, request.look.lutIntensity)))
              graded = lutImg.applyingFilter("CIColorMatrix", parameters: [
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: alpha)
              ]).composited(over: satCon)
            }
          }
          req.finish(with: graded.cropped(to: req.sourceImage.extent), context: nil)
        }
        session.videoComposition = comp
      }
    }
    session.outputURL = outUrl
    session.outputFileType = .mp4
    await session.export()
    if cancelled || session.status != .completed {
      throw session.error ?? PigeonError(code: "EXPORT_FAILED", message: "Export failed or cancelled", details: nil)
    }
    onProgress(1.0)
    let info = inspect(filePath: outUrl.path)
    var galleryId: String?
    var saved = false
    if request.saveToGallery && info.fileSizeBytes > 0 {
      galleryId = try? await PhotoLibrarySaver.saveVideoToPhotos(fileUrl: outUrl)
      saved = galleryId != nil
    }
    return RecordedFileOutput(
      role: "export",
      filePath: outUrl.path,
      galleryUri: galleryId,
      width: info.width,
      height: info.height,
      durationMs: info.durationMs,
      fileSizeBytes: info.fileSizeBytes,
      codec: request.codec,
      savedToGallery: saved
    )
  }
}
