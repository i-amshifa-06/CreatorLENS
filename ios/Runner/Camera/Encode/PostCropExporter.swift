import AVFoundation
import CoreVideo
import Foundation

final class PostCropExporter {
  private var isCancelled = false

  func cancel() {
    isCancelled = true
  }

  func export(
    request: PostExportRequest,
    onProgress: @escaping (Double) -> Void
  ) async throws -> RecordedFileOutput {
    isCancelled = false
    let srcUrl = URL(fileURLWithPath: request.sourceFilePath)
    let asset = AVURLAsset(url: srcUrl)

    let outDir = srcUrl.deletingLastPathComponent()
    let outUrl = outDir.appendingPathComponent("creatorlens_\(request.sessionId)_portrait.mp4")
    if FileManager.default.fileExists(atPath: outUrl.path) {
      try FileManager.default.removeItem(at: outUrl)
    }

    let reader = try AVAssetReader(asset: asset)
    let videoTracks = try await asset.loadTracks(withMediaType: .video)
    guard let videoTrack = videoTracks.first else {
      throw PigeonError(code: "TIER_C_NO_VIDEO", message: "Master video has no video track", details: nil)
    }
    let duration = try await asset.load(.duration)
    let durationSec = max(0.001, CMTimeGetSeconds(duration))

    let readerVideoOut = AVAssetReaderTrackOutput(
      track: videoTrack,
      outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
    )
    reader.add(readerVideoOut)

    let audioTracks = try await asset.loadTracks(withMediaType: .audio)
    var readerAudioOut: AVAssetReaderTrackOutput?
    if let aTrack = audioTracks.first {
      let out = AVAssetReaderTrackOutput(track: aTrack, outputSettings: nil)
      if reader.canAdd(out) {
        reader.add(out)
        readerAudioOut = out
      }
    }

    let writer = try AVAssetWriter(outputURL: outUrl, fileType: .mp4)
    writer.movieFragmentInterval = CMTime(seconds: 2, preferredTimescale: 600)
    let avCodec: AVVideoCodecType = (request.codec == .hevc) ? .hevc : .h264
    let vInput = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: avCodec,
        AVVideoWidthKey: Int(request.targetWidth),
        AVVideoHeightKey: Int(request.targetHeight),
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: Int(request.videoBitrateBps)
        ]
      ]
    )
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: vInput,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: Int(request.targetWidth),
        kCVPixelBufferHeightKey as String: Int(request.targetHeight),
      ]
    )
    writer.add(vInput)

    var aInput: AVAssetWriterInput?
    if readerAudioOut != nil {
      let ai = AVAssetWriterInput(mediaType: .audio, outputSettings: nil)
      if writer.canAdd(ai) {
        writer.add(ai)
        aInput = ai
      }
    }

    reader.startReading()
    writer.startWriting()
    writer.startSession(atSourceTime: .zero)

    let cropTransform = CropTransform()
    let rect = CropTransform.computeRect(
      centerX: request.crop.centerX,
      centerY: request.crop.centerY,
      zoom: request.crop.zoom,
      sourceAspectRatio: 16.0 / 9.0,
      targetAspectRatio: request.crop.targetAspectRatio
    )

    while reader.status == .reading && !isCancelled {
      if vInput.isReadyForMoreMediaData, let sample = readerVideoOut.copyNextSampleBuffer() {
        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
        if let px = CMSampleBufferGetImageBuffer(sample),
           let cropped = cropTransform.renderCroppedPixelBuffer(
             source: px,
             into: adaptor.pixelBufferPool,
             targetWidth: Int(request.targetWidth),
             targetHeight: Int(request.targetHeight),
             rect: rect
           ) {
          adaptor.append(cropped, withPresentationTime: pts)
        }
        onProgress(min(1.0, max(0.0, CMTimeGetSeconds(pts) / durationSec)))
      } else if let aOut = readerAudioOut, let ai = aInput, ai.isReadyForMoreMediaData,
                let aSample = aOut.copyNextSampleBuffer() {
        ai.append(aSample)
      } else {
        try await Task.sleep(nanoseconds: 5_000_000)
      }
    }

    if isCancelled {
      reader.cancelReading()
      writer.cancelWriting()
      try? FileManager.default.removeItem(at: outUrl)
      throw PigeonError(code: "TIER_C_CANCELLED", message: "Tier C export cancelled", details: nil)
    }

    vInput.markAsFinished()
    aInput?.markAsFinished()
    await withCheckedContinuation { cont in
      writer.finishWriting { cont.resume() }
    }

    let attrs = try? FileManager.default.attributesOfItem(atPath: outUrl.path)
    let fileSize = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
    var galleryId: String?
    var saved = false
    if request.saveToGallery && fileSize > 0 {
      galleryId = try? await PhotoLibrarySaver.saveVideoToPhotos(fileUrl: outUrl)
      saved = galleryId != nil
    }

    return RecordedFileOutput(
      role: "portrait",
      filePath: outUrl.path,
      galleryUri: galleryId,
      width: request.targetWidth,
      height: request.targetHeight,
      durationMs: Int64(durationSec * 1000.0),
      fileSizeBytes: fileSize,
      codec: request.codec,
      savedToGallery: saved
    )
  }
}
