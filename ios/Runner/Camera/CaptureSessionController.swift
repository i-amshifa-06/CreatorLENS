import AVFoundation
import CoreMotion
import Flutter
import Foundation

final class CaptureSessionController: NSObject,
  AVCaptureVideoDataOutputSampleBufferDelegate,
  AVCaptureAudioDataOutputSampleBufferDelegate
{
  private let textureRegistry: FlutterTextureRegistry
  private let eventApi: CameraEventFlutterApi
  private let sessionQueue = DispatchQueue(label: "com.creatorlens.app.captureSession")
  private let sampleQueue = DispatchQueue(label: "com.creatorlens.app.videoSample")
  private let audioQueue = DispatchQueue(label: "com.creatorlens.app.audioSample")
  private let motionManager = CMMotionManager()

  private let renderer = MetalPreviewRenderer()
  private var textureId: Int64?
  private var captureSession: AVCaptureSession?
  private var activeDevice: AVCaptureDevice?
  private var videoConnection: AVCaptureConnection?
  private var activeCameraId: String?
  private var histogramEnabled = false
  private var frameCounter: Int = 0
  var recordingCoordinator: RecordingCoordinator?
  var lutPipeline: LutPipeline?

  init(textureRegistry: FlutterTextureRegistry, eventApi: CameraEventFlutterApi) {
    self.textureRegistry = textureRegistry
    self.eventApi = eventApi
    super.init()
  }

  func startPreview(cameraId: String?) async throws -> PreviewSessionInfo {
    stopPreviewSync()

    let device = try selectDevice(cameraId: cameraId)
    let session = AVCaptureSession()
    session.beginConfiguration()
    if session.canSetSessionPreset(.hd1920x1080) {
      session.sessionPreset = .hd1920x1080
    } else {
      session.sessionPreset = .high
    }

    let input = try AVCaptureDeviceInput(device: device)
    guard session.canAddInput(input) else {
      session.commitConfiguration()
      throw PigeonError(code: "CAMERA_INPUT_ERROR", message: "Unable to attach camera input", details: nil)
    }
    session.addInput(input)

    if let mic = AVCaptureDevice.default(for: .audio),
       let micInput = try? AVCaptureDeviceInput(device: mic),
       session.canAddInput(micInput) {
      session.addInput(micInput)
    }

    let videoOutput = AVCaptureVideoDataOutput()
    videoOutput.videoSettings = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ]
    videoOutput.alwaysDiscardsLateVideoFrames = true
    videoOutput.setSampleBufferDelegate(self, queue: sampleQueue)
    guard session.canAddOutput(videoOutput) else {
      session.commitConfiguration()
      throw PigeonError(code: "CAMERA_OUTPUT_ERROR", message: "Unable to attach video output", details: nil)
    }
    session.addOutput(videoOutput)

    let audioOutput = AVCaptureAudioDataOutput()
    audioOutput.setSampleBufferDelegate(self, queue: audioQueue)
    if session.canAddOutput(audioOutput) {
      session.addOutput(audioOutput)
    }

    session.commitConfiguration()

    let regId = textureRegistry.register(renderer)
    self.textureId = regId
    self.captureSession = session
    self.activeDevice = device
    self.videoConnection = videoOutput.connection(with: .video)
    self.activeCameraId = device.uniqueID

    sessionQueue.async {
      session.startRunning()
    }
    startHorizonUpdates()

    let dims = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
    Task { @MainActor in
      try? await self.eventApi.onCameraEvent(
        event: CameraEvent(
          type: .previewStarted,
          message: "Preview started on \(device.localizedName)",
          cameraId: device.uniqueID
        )
      )
    }

    return PreviewSessionInfo(
      textureId: regId,
      cameraId: device.uniqueID,
      previewWidth: Int64(dims.width),
      previewHeight: Int64(dims.height),
      sensorOrientationDegrees: 90,
      isFrontFacing: device.position == .front
    )
  }

  func switchCamera(cameraId: String) async throws -> PreviewSessionInfo {
    return try await startPreview(cameraId: cameraId)
  }

  func setTargetFps(fps: Int64) throws {
    guard let device = activeDevice else { return }
    let target = Double(fps)
    let matchingFormat = device.formats.first { format in
      format.videoSupportedFrameRateRanges.contains { range in
        range.minFrameRate <= target && range.maxFrameRate >= target
      }
    }
    captureSession?.beginConfiguration()
    if matchingFormat != nil {
      captureSession?.sessionPreset = .inputPriority
    }
    defer { captureSession?.commitConfiguration() }
    try device.lockForConfiguration()
    defer { device.unlockForConfiguration() }
    if let format = matchingFormat {
      device.activeFormat = format
    }
    let duration = CMTime(value: 1, timescale: CMTimeScale(fps))
    device.activeVideoMinFrameDuration = duration
    device.activeVideoMaxFrameDuration = duration
  }

  func applyManualControls(controls: ManualControlsConfig) throws {
    histogramEnabled = controls.histogramEnabled
    guard let device = activeDevice else { return }
    try ManualControlsApplier.apply(device: device, connection: videoConnection, controls: controls)
  }

  func triggerTapToFocus(normX: Double, normY: Double) throws {
    guard let device = activeDevice else { return }
    try ManualControlsApplier.triggerTapToFocus(device: device, normX: normX, normY: normY)
  }

  private func startHorizonUpdates() {
    guard motionManager.isAccelerometerAvailable else { return }
    motionManager.accelerometerUpdateInterval = 0.08
    motionManager.startAccelerometerUpdates(to: OperationQueue()) { [weak self] data, _ in
      guard let self = self, let accel = data?.acceleration else { return }
      let angleDeg = atan2(accel.x, -accel.y) * 180.0 / Double.pi
      Task { @MainActor in
        try? await self.eventApi.onCameraEvent(
          event: CameraEvent(type: .levelAngle, message: "level", levelDegrees: angleDeg)
        )
      }
    }
  }

  func stopPreview() async {
    stopPreviewSync()
  }

  func stopPreviewSync() {
    let prevId = activeCameraId
    if let session = captureSession {
      sessionQueue.async {
        if session.isRunning {
          session.stopRunning()
        }
      }
    }
    captureSession = nil
    activeDevice = nil
    videoConnection = nil
    activeCameraId = nil
    motionManager.stopAccelerometerUpdates()
    renderer.clear()
    if let id = textureId {
      textureRegistry.unregisterTexture(id)
      textureId = nil
    }
    if let prevId = prevId {
      Task { @MainActor in
        try? await self.eventApi.onCameraEvent(
          event: CameraEvent(type: .previewStopped, message: "Preview stopped", cameraId: prevId)
        )
      }
    }
  }

  func captureOutput(
    _ output: AVCaptureOutput,
    didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    if output is AVCaptureAudioDataOutput {
      recordingCoordinator?.handleAudioSampleBuffer(sampleBuffer)
      return
    }
    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
    recordingCoordinator?.handleVideoPixelBuffer(pixelBuffer, presentationTime: pts)

    let previewBuffer = lutPipeline?.applyToPixelBuffer(
      pixelBuffer,
      respectSplitPreview: true
    ) ?? pixelBuffer
    renderer.updateFrame(previewBuffer)
    frameCounter += 1
    if histogramEnabled && (frameCounter % 4 == 0) {
      let bins = computeHistogramSubsampled(pixelBuffer: pixelBuffer)
      Task { @MainActor in
        try? await self.eventApi.onCameraEvent(
          event: CameraEvent(type: .histogramData, message: "histogram", histogramBins: bins)
        )
      }
    }
    if let id = textureId {
      DispatchQueue.main.async { [weak self] in
        self?.textureRegistry.textureFrameAvailable(id)
      }
    }
  }

  private func computeHistogramSubsampled(pixelBuffer: CVPixelBuffer) -> [Double] {
    CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return Array(repeating: 0.0, count: 32) }
    let width = CVPixelBufferGetWidth(pixelBuffer)
    let height = CVPixelBufferGetHeight(pixelBuffer)
    let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
    var bins = Array(repeating: 0, count: 32)
    let ptr = base.assumingMemoryBound(to: UInt8.self)
    for y in stride(from: 0, to: height, by: 16) {
      let row = ptr.advanced(by: y * bytesPerRow)
      for x in stride(from: 0, to: width, by: 16) {
        let px = x * 4
        let b = Int(row[px])
        let g = Int(row[px + 1])
        let r = Int(row[px + 2])
        let luma = (54 * r + 183 * g + 19 * b) >> 8
        let idx = min(31, max(0, (luma * 32) / 256))
        bins[idx] += 1
      }
    }
    let maxVal = max(1, bins.max() ?? 1)
    return bins.map { Double($0) / Double(maxVal) }
  }

  private func selectDevice(cameraId: String?) throws -> AVCaptureDevice {
    if let cameraId = cameraId, let specific = AVCaptureDevice(uniqueID: cameraId) {
      return specific
    }
    if let back = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) {
      return back
    }
    if let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) {
      return front
    }
    throw PigeonError(code: "NO_CAMERA", message: "No camera device found on this iOS device", details: nil)
  }
}
