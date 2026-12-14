import AVFoundation
import CoreVideo
import Foundation

final class WriterPipeline {
  private let writer: AVAssetWriter
  private let videoInput: AVAssetWriterInput
  let pixelAdaptor: AVAssetWriterInputPixelBufferAdaptor
  private var audioInput: AVAssetWriterInput?

  private let lock = NSLock()
  private var sessionStarted = false
  private var firstVideoPts: CMTime?
  private var lastVideoPts: CMTime?
  private let onFirstFrameAccepted: () -> Void

  init(
    outputUrl: URL,
    width: Int,
    height: Int,
    videoBitrateBps: Int,
    codec: VideoCodecType,
    enableAudio: Bool,
    audioSampleRate: Int,
    audioBitrateBps: Int,
    onFirstFrameAccepted: @escaping () -> Void
  ) throws {
    self.onFirstFrameAccepted = onFirstFrameAccepted
    if FileManager.default.fileExists(atPath: outputUrl.path) {
      try FileManager.default.removeItem(at: outputUrl)
    }

    let assetWriter = try AVAssetWriter(outputURL: outputUrl, fileType: .mp4)
    assetWriter.movieFragmentInterval = CMTime(seconds: 2, preferredTimescale: 600)

    let avCodec: AVVideoCodecType = (codec == .hevc) ? .hevc : .h264
    let videoSettings: [String: Any] = [
      AVVideoCodecKey: avCodec,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: videoBitrateBps
      ]
    ]
    let vInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    vInput.expectsMediaDataInRealTime = true
    guard assetWriter.canAdd(vInput) else {
      throw PigeonError(code: "WRITER_VIDEO_ERROR", message: "Cannot add video writer input", details: nil)
    }
    assetWriter.add(vInput)

    let adaptorAttrs: [String: Any] = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: width,
      kCVPixelBufferHeightKey as String: height
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: vInput,
      sourcePixelBufferAttributes: adaptorAttrs
    )

    if enableAudio {
      let audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: audioSampleRate,
        AVNumberOfChannelsKey: 1,
        AVEncoderBitRateKey: audioBitrateBps
      ]
      let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
      aInput.expectsMediaDataInRealTime = true
      if assetWriter.canAdd(aInput) {
        assetWriter.add(aInput)
        self.audioInput = aInput
      }
    }

    guard assetWriter.startWriting() else {
      throw assetWriter.error ?? PigeonError(code: "WRITER_START_ERROR", message: "AVAssetWriter failed to start", details: nil)
    }

    self.writer = assetWriter
    self.videoInput = vInput
    self.pixelAdaptor = adaptor
  }

  func appendVideoPixelBuffer(_ pixelBuffer: CVPixelBuffer, presentationTime: CMTime) {
    lock.lock()
    defer { lock.unlock() }
    guard writer.status == .writing else { return }

    if !sessionStarted {
      writer.startSession(atSourceTime: presentationTime)
      sessionStarted = true
      firstVideoPts = presentationTime
    }

    guard videoInput.isReadyForMoreMediaData else { return }
    if pixelAdaptor.append(pixelBuffer, withPresentationTime: presentationTime) {
      let wasFirst = (lastVideoPts == nil)
      lastVideoPts = presentationTime
      if wasFirst {
        onFirstFrameAccepted()
      }
    }
  }

  func appendAudioSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
    lock.lock()
    defer { lock.unlock() }
    guard sessionStarted, writer.status == .writing, let aInput = audioInput else { return }
    if aInput.isReadyForMoreMediaData {
      aInput.append(sampleBuffer)
    }
  }

  func finish() async throws -> Int64 {
    videoInput.markAsFinished()
    audioInput?.markAsFinished()
    await withCheckedContinuation { continuation in
      writer.finishWriting {
        continuation.resume()
      }
    }
    if let error = writer.error {
      throw error
    }
    if let first = firstVideoPts, let last = lastVideoPts {
      let delta = CMTimeSubtract(last, first)
      return max(0, Int64(CMTimeGetSeconds(delta) * 1000.0))
    }
    return 0
  }
}
