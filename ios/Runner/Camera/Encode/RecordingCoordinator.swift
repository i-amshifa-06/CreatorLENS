import AVFoundation
import Foundation

final class RecordingCoordinator {
  private let storageMonitor: StorageMonitor
  private let eventApi: CameraEventFlutterApi
  private let lutPipeline: LutPipeline
  private let audioPipeline = AudioPipeline()
  private let cropTransform = CropTransform()

  private var primaryWriter: WriterPipeline?
  private var secondaryWriter: WriterPipeline?
  private var activeConfig: RecordingConfig?
  private var primaryFileUrl: URL?
  private var secondaryFileUrl: URL?
  private var isRecordingActive = false
  private var isPaused = false
  private var firstVideoTimeSec: Double?
  private var pauseStartTimeSec: Double?
  private var pausedAccumulatedSec: Double = 0.0
  private var cropKeyframes: [[String: Any]] = []

  init(storageMonitor: StorageMonitor, eventApi: CameraEventFlutterApi, lutPipeline: LutPipeline) {
    self.storageMonitor = storageMonitor
    self.eventApi = eventApi
    self.lutPipeline = lutPipeline
  }

  var isRecording: Bool { isRecordingActive }

  func pauseRecording() {
    guard isRecordingActive, !isPaused else { return }
    isPaused = true
    pauseStartTimeSec = CFAbsoluteTimeGetCurrent()
    emitEvent(CameraEvent(type: .recordingPaused, message: "Recording paused", sessionId: activeConfig?.sessionId))
  }

  func resumeRecording() {
    guard isRecordingActive, isPaused else { return }
    if let pStart = pauseStartTimeSec {
      pausedAccumulatedSec += max(0.0, CFAbsoluteTimeGetCurrent() - pStart)
    }
    pauseStartTimeSec = nil
    isPaused = false
    emitEvent(CameraEvent(type: .recordingResumed, message: "Recording resumed", sessionId: activeConfig?.sessionId))
  }

  func updateLiveCrop(crop: CropWindowConfig) {
    cropTransform.setTarget(
      centerX: crop.centerX,
      centerY: crop.centerY,
      zoom: crop.zoom,
      aspectRatio: crop.targetAspectRatio
    )
    if isRecordingActive {
      let tsMs = Int64(max(0.0, (CFAbsoluteTimeGetCurrent() - (firstVideoTimeSec ?? CFAbsoluteTimeGetCurrent())) * 1000.0))
      cropKeyframes.append([
        "timestampMs": tsMs,
        "centerX": crop.centerX,
        "centerY": crop.centerY,
        "zoom": crop.zoom,
        "targetAspectRatio": crop.targetAspectRatio,
      ])
    }
  }

  func handleThermalLevelChanged(_ level: ThermalLevel) {
    guard isRecordingActive else { return }
    if level == .serious {
      emitEvent(
        CameraEvent(
          type: .thermalChanged,
          message: "Device temperature serious: consider dropping dual tier.",
          sessionId: activeConfig?.sessionId,
          thermalLevel: level
        )
      )
    } else if level == .critical {
      emitEvent(
        CameraEvent(
          type: .thermalChanged,
          message: "Device temperature critical: stopping and finalizing files safely.",
          sessionId: activeConfig?.sessionId,
          thermalLevel: level
        )
      )
      Task {
        _ = try? await self.stopRecording()
      }
    }
  }

  func runDualDryRun(codec: VideoCodecType) async throws -> DryRunResult {
    let tempDir = FileManager.default.temporaryDirectory
    let fileA = tempDir.appendingPathComponent("dry_a_\(UUID().uuidString).mp4")
    let fileB = tempDir.appendingPathComponent("dry_b_\(UUID().uuidString).mp4")
    defer {
      try? FileManager.default.removeItem(at: fileA)
      try? FileManager.default.removeItem(at: fileB)
    }

    let writerA = try WriterPipeline(
      outputUrl: fileA,
      width: 3840,
      height: 2160,
      videoBitrateBps: 28_000_000,
      codec: codec,
      enableAudio: false,
      audioSampleRate: 48000,
      audioBitrateBps: 192_000,
      onFirstFrameAccepted: {}
    )
    let writerB = try WriterPipeline(
      outputUrl: fileB,
      width: 1080,
      height: 1920,
      videoBitrateBps: 10_000_000,
      codec: codec,
      enableAudio: false,
      audioSampleRate: 48000,
      audioBitrateBps: 192_000,
      onFirstFrameAccepted: {}
    )
    self.primaryWriter = writerA
    self.secondaryWriter = writerB
    self.isRecordingActive = true

    try await Task.sleep(nanoseconds: 1_800_000_000)

    self.isRecordingActive = false
    self.primaryWriter = nil
    self.secondaryWriter = nil
    _ = try? await writerA.finish()
    _ = try? await writerB.finish()

    let sizeA = ((try? FileManager.default.attributesOfItem(atPath: fileA.path)[.size]) as? NSNumber)?.int64Value ?? 0
    let sizeB = ((try? FileManager.default.attributesOfItem(atPath: fileB.path)[.size]) as? NSNumber)?.int64Value ?? 0
    if sizeA > 4096 && sizeB > 2048 {
      return DryRunResult(
        verifiedTier: .tierA,
        tier60FpsSupported: false,
        reason: "iOS dry run verified Tier A 4K + 1080x1920 dual AVAssetWriter.",
        notes: ["Tier A (30fps): PASS"]
      )
    }
    return DryRunResult(
      verifiedTier: .tierB,
      tier60FpsSupported: false,
      reason: "iOS dry run selected Tier B 1080p + native 608x1080.",
      notes: ["Tier A: sizeA=\(sizeA), sizeB=\(sizeB)"]
    )
  }

  func startRecording(config: RecordingConfig) throws -> String {
    guard !isRecordingActive else {
      throw PigeonError(code: "RECORDING_ACTIVE", message: "Recording already in progress", details: nil)
    }
    let isDualLive = config.outputMode == .dual &&
      (config.dualTier == .tierA || config.dualTier == .tierB) &&
      config.secondaryWidth > 0 && config.secondaryHeight > 0

    let totalBitrate = config.videoBitrateBps +
      (isDualLive ? config.secondaryVideoBitrateBps : 0) +
      (config.enableAudio ? config.audioBitrateBps : 0)
    let storage = storageMonitor.getStatus(totalBitrateBps: totalBitrate)
    if storage.isCriticalSpace {
      throw PigeonError(code: "LOW_STORAGE", message: "Insufficient storage space", details: nil)
    }

    let dir = try storageMonitor.recordingsDirectory()
    let urlA = dir.appendingPathComponent("creatorlens_\(config.sessionId)_primary.mp4")
    let urlB = isDualLive ? dir.appendingPathComponent("creatorlens_\(config.sessionId)_portrait.mp4") : nil

    emitEvent(CameraEvent(type: .recordingStarting, message: "Arming AVAssetWriter...", sessionId: config.sessionId))

    cropTransform.setTarget(
      centerX: config.initialCrop.centerX,
      centerY: config.initialCrop.centerY,
      zoom: config.initialCrop.zoom,
      aspectRatio: config.initialCrop.targetAspectRatio
    )
    cropTransform.snapToTarget()
    cropKeyframes = [[
      "timestampMs": 0,
      "centerX": config.initialCrop.centerX,
      "centerY": config.initialCrop.centerY,
      "zoom": config.initialCrop.zoom,
      "targetAspectRatio": config.initialCrop.targetAspectRatio,
    ]]
    firstVideoTimeSec = CFAbsoluteTimeGetCurrent()

    var emittedStarted = false
    let wA = try WriterPipeline(
      outputUrl: urlA,
      width: Int(config.width),
      height: Int(config.height),
      videoBitrateBps: Int(config.videoBitrateBps),
      codec: config.codec,
      enableAudio: config.enableAudio,
      audioSampleRate: Int(config.audioSampleRate),
      audioBitrateBps: Int(config.audioBitrateBps),
      onFirstFrameAccepted: { [weak self] in
        guard !emittedStarted else { return }
        emittedStarted = true
        self?.emitEvent(
          CameraEvent(
            type: .recordingStarted,
            message: "Encoder accepted first frame",
            sessionId: config.sessionId
          )
        )
      }
    )

    var wB: WriterPipeline?
    if isDualLive, let urlB = urlB {
      wB = try WriterPipeline(
        outputUrl: urlB,
        width: Int(config.secondaryWidth),
        height: Int(config.secondaryHeight),
        videoBitrateBps: Int(config.secondaryVideoBitrateBps),
        codec: config.codec,
        enableAudio: config.enableAudio,
        audioSampleRate: Int(config.audioSampleRate),
        audioBitrateBps: Int(config.audioBitrateBps),
        onFirstFrameAccepted: {}
      )
    }

    self.primaryWriter = wA
    self.secondaryWriter = wB
    self.activeConfig = config
    self.primaryFileUrl = urlA
    self.secondaryFileUrl = urlB
    self.lutPipeline.setRecordingLocked(true)
    self.isRecordingActive = true
    return config.sessionId
  }

  func handleVideoPixelBuffer(_ pixelBuffer: CVPixelBuffer, presentationTime: CMTime) {
    guard isRecordingActive, !isPaused, let primary = primaryWriter else { return }
    let adjustedPts = CMTimeSubtract(
      presentationTime,
      CMTime(seconds: pausedAccumulatedSec, preferredTimescale: presentationTime.timescale)
    )
    let gradedSource = lutPipeline.shouldBakeRecording
      ? lutPipeline.applyToPixelBuffer(pixelBuffer, respectSplitPreview: false)
      : pixelBuffer
    let srcW = Double(CVPixelBufferGetWidth(gradedSource))
    let srcH = Double(max(1, CVPixelBufferGetHeight(gradedSource)))
    let cropRect = cropTransform.stepAndComputeRect(sourceAspectRatio: srcW / srcH)

    if let cfg = activeConfig,
       (cfg.outputMode == .portraitOnly || cfg.outputMode == .square || cfg.outputMode == .customCrop),
       let cropped = cropTransform.renderCroppedPixelBuffer(
         source: gradedSource,
         into: primary.pixelAdaptor.pixelBufferPool,
         targetWidth: Int(cfg.width),
         targetHeight: Int(cfg.height),
         rect: cropRect
       ) {
      primary.appendVideoPixelBuffer(cropped, presentationTime: adjustedPts)
    } else {
      primary.appendVideoPixelBuffer(gradedSource, presentationTime: adjustedPts)
    }

    if let secondary = secondaryWriter, let cfg = activeConfig,
       let cropped = cropTransform.renderCroppedPixelBuffer(
         source: gradedSource,
         into: secondary.pixelAdaptor.pixelBufferPool,
         targetWidth: Int(cfg.secondaryWidth),
         targetHeight: Int(cfg.secondaryHeight),
         rect: cropRect
       ) {
      secondary.appendVideoPixelBuffer(cropped, presentationTime: adjustedPts)
    }
  }

  func handleAudioSampleBuffer(_ sampleBuffer: CMSampleBuffer) {
    guard isRecordingActive, !isPaused else { return }
    primaryWriter?.appendAudioSampleBuffer(sampleBuffer)
    secondaryWriter?.appendAudioSampleBuffer(sampleBuffer)
    if let db = audioPipeline.computeLevelDbIfDue(from: sampleBuffer), let sid = activeConfig?.sessionId {
      emitEvent(CameraEvent(type: .audioLevel, message: "audio_level", sessionId: sid, audioLevelDb: db))
    }
  }

  func stopRecording() async throws -> RecordingSessionResult {
    guard isRecordingActive, let pWriter = primaryWriter, let cfg = activeConfig, let urlA = primaryFileUrl else {
      throw PigeonError(code: "NOT_RECORDING", message: "No active recording session", details: nil)
    }
    let sWriter = secondaryWriter
    let urlB = secondaryFileUrl

    isRecordingActive = false
    lutPipeline.setRecordingLocked(false)
    primaryWriter = nil
    secondaryWriter = nil
    activeConfig = nil
    primaryFileUrl = nil
    secondaryFileUrl = nil

    let durA = try await pWriter.finish()
    let durB = (try? await sWriter?.finish()) ?? 0

    let primaryRole: String
    switch cfg.outputMode {
    case .dual, .landscapeOnly: primaryRole = "landscape"
    case .portraitOnly: primaryRole = "portrait"
    case .square: primaryRole = "square"
    case .customCrop: primaryRole = "custom"
    }

    var outputs: [RecordedFileOutput] = []
    outputs.append(await finalizeOutput(role: primaryRole, url: urlA, width: cfg.width, height: cfg.height, durationMs: durA, codec: cfg.codec, saveToGallery: cfg.saveToGallery))
    if let urlB = urlB, FileManager.default.fileExists(atPath: urlB.path) {
      outputs.append(await finalizeOutput(role: "portrait", url: urlB, width: cfg.secondaryWidth, height: cfg.secondaryHeight, durationMs: durB, codec: cfg.codec, saveToGallery: cfg.saveToGallery))
    }

    let cropJsonData = try? JSONSerialization.data(withJSONObject: ["version": 1, "keyframes": cropKeyframes])
    let cropJson = cropJsonData.flatMap { String(data: $0, encoding: .utf8) }
    let requiresPost = cfg.outputMode == .dual && cfg.dualTier == .tierC

    let result = RecordingSessionResult(
      sessionId: cfg.sessionId,
      outputs: outputs,
      cropPathJson: cropJson,
      requiresPostExport: requiresPost,
      errorMessage: nil
    )

    emitEvent(
      CameraEvent(
        type: .recordingStopped,
        message: "Recording finalized",
        sessionId: cfg.sessionId,
        recordingResult: result
      )
    )
    return result
  }

  private func finalizeOutput(
    role: String,
    url: URL,
    width: Int64,
    height: Int64,
    durationMs: Int64,
    codec: VideoCodecType,
    saveToGallery: Bool
  ) async -> RecordedFileOutput {
    let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
    let fileSize = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
    var galleryId: String?
    var saved = false
    if saveToGallery && fileSize > 0 {
      galleryId = try? await PhotoLibrarySaver.saveVideoToPhotos(fileUrl: url)
      saved = galleryId != nil
    }
    return RecordedFileOutput(
      role: role,
      filePath: url.path,
      galleryUri: galleryId,
      width: width,
      height: height,
      durationMs: durationMs,
      fileSizeBytes: fileSize,
      codec: codec,
      savedToGallery: saved
    )
  }

  private func emitEvent(_ event: CameraEvent) {
    Task { @MainActor in
      try? await self.eventApi.onCameraEvent(event: event)
    }
  }
}
