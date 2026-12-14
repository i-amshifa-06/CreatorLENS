import AVFoundation
import Flutter
import Photos
import UIKit

final class PigeonApiImpl: CameraHostApi {
  private let capabilityProbe = CapabilityProbe()
  private let storageMonitor = StorageMonitor()
  private let controller: CaptureSessionController
  private let recordingCoordinator: RecordingCoordinator
  private let postCropExporter = PostCropExporter()
  private let videoExporter = VideoExporter()
  private let lutPipeline = LutPipeline()
  private let playbackController: PlaybackController
  private let eventApi: CameraEventFlutterApi
  private var thermalMonitor: ThermalMonitor?

  init(textureRegistry: FlutterTextureRegistry, eventApi: CameraEventFlutterApi) {
    self.eventApi = eventApi
    self.controller = CaptureSessionController(textureRegistry: textureRegistry, eventApi: eventApi)
    self.recordingCoordinator = RecordingCoordinator(
      storageMonitor: storageMonitor,
      eventApi: eventApi,
      lutPipeline: lutPipeline
    )
    self.playbackController = PlaybackController(textureRegistry: textureRegistry)
    self.controller.recordingCoordinator = self.recordingCoordinator
    self.controller.lutPipeline = self.lutPipeline

    let tm = ThermalMonitor { [weak self] level in
      self?.recordingCoordinator.handleThermalLevelChanged(level)
      Task { @MainActor in
        try? await eventApi.onCameraEvent(
          event: CameraEvent(
            type: .thermalChanged,
            message: "Thermal state: \(level)",
            thermalLevel: level
          )
        )
      }
    }
    self.thermalMonitor = tm
    tm.start()
  }

  func checkPermissions() async throws -> PermissionSnapshot {
    return PermissionSnapshot(
      camera: mapAVStatus(AVCaptureDevice.authorizationStatus(for: .video)),
      microphone: mapAVStatus(AVCaptureDevice.authorizationStatus(for: .audio)),
      photosAddOnly: mapPhotosStatus(PHPhotoLibrary.authorizationStatus(for: .addOnly))
    )
  }

  func requestCameraAndMicPermissions() async throws -> PermissionSnapshot {
    _ = await AVCaptureDevice.requestAccess(for: .video)
    _ = await AVCaptureDevice.requestAccess(for: .audio)
    return try await checkPermissions()
  }

  func openAppSettings() async throws -> Bool {
    guard let url = URL(string: UIApplication.openSettingsURLString) else {
      return false
    }
    return await MainActor.run {
      guard UIApplication.shared.canOpenURL(url) else { return false }
      UIApplication.shared.open(url)
      return true
    }
  }

  func probeCapabilities() async throws -> DeviceCapabilities {
    return capabilityProbe.probe()
  }

  func runDualDryRun(cameraId: String, codec: VideoCodecType) async throws -> DryRunResult {
    _ = try await controller.startPreview(cameraId: cameraId)
    return try await recordingCoordinator.runDualDryRun(codec: codec)
  }

  func startPreview(cameraId: String?) async throws -> PreviewSessionInfo {
    let perms = try await checkPermissions()
    guard perms.camera == .granted else {
      throw PigeonError(
        code: "PERMISSION_DENIED",
        message: "Camera permission is required before starting preview.",
        details: nil
      )
    }
    return try await controller.startPreview(cameraId: cameraId)
  }

  func stopPreview() async throws {
    if recordingCoordinator.isRecording {
      _ = try? await recordingCoordinator.stopRecording()
    }
    await controller.stopPreview()
  }

  func switchCamera(cameraId: String) async throws -> PreviewSessionInfo {
    guard !recordingCoordinator.isRecording else {
      throw PigeonError(code: "RECORDING_ACTIVE", message: "Stop recording before switching cameras.", details: nil)
    }
    return try await controller.switchCamera(cameraId: cameraId)
  }

  func setTargetFps(fps: Int64) async throws {
    guard !recordingCoordinator.isRecording else {
      throw PigeonError(code: "RECORDING_ACTIVE", message: "Stop recording before changing frame rate.", details: nil)
    }
    try controller.setTargetFps(fps: fps)
  }

  func applyManualControls(controls: ManualControlsConfig) async throws {
    try controller.applyManualControls(controls: controls)
  }

  func applyColorLook(look: ColorLookConfig) async throws {
    guard !recordingCoordinator.isRecording else {
      throw PigeonError(
        code: "RECORDING_ACTIVE",
        message: "Stop active recording before changing color preset or look.",
        details: nil
      )
    }
    try lutPipeline.updateLook(look)
  }

  func triggerTapToFocus(normalizedX: Double, normalizedY: Double) async throws {
    try controller.triggerTapToFocus(normX: normalizedX, normY: normalizedY)
  }

  func updateLiveCrop(crop: CropWindowConfig) async throws {
    recordingCoordinator.updateLiveCrop(crop: crop)
  }

  func getStorageStatus(totalBitrateBps: Int64) async throws -> StorageStatus {
    return storageMonitor.getStatus(totalBitrateBps: totalBitrateBps)
  }

  func getBatteryPercent() async throws -> Int64 {
    UIDevice.current.isBatteryMonitoringEnabled = true
    let level = UIDevice.current.batteryLevel
    return level < 0 ? -1 : Int64(level * 100.0)
  }

  func startRecording(config: RecordingConfig) async throws -> String {
    let perms = try await checkPermissions()
    guard perms.camera == .granted else {
      throw PigeonError(code: "PERMISSION_DENIED", message: "Camera permission is required.", details: nil)
    }
    if config.enableAudio && perms.microphone != .granted {
      throw PigeonError(code: "MIC_PERMISSION_DENIED", message: "Microphone permission is required.", details: nil)
    }
    return try recordingCoordinator.startRecording(config: config)
  }

  func pauseRecording() async throws {
    recordingCoordinator.pauseRecording()
  }

  func resumeRecording() async throws {
    recordingCoordinator.resumeRecording()
  }

  func stopRecording() async throws -> RecordingSessionResult {
    return try await recordingCoordinator.stopRecording()
  }

  func runTierCPostExport(request: PostExportRequest) async throws -> RecordedFileOutput {
    return try await postCropExporter.export(request: request) { progress in
      Task { @MainActor in
        try? await self.eventApi.onCameraEvent(
          event: CameraEvent(
            type: .postExportProgress,
            message: "Generating 9:16 portrait...",
            sessionId: request.sessionId,
            exportProgress: progress
          )
        )
      }
    }
  }

  func cancelTierCPostExport() async throws {
    postCropExporter.cancel()
  }

  func inspectVideoFile(filePath: String) async throws -> VideoFileInspection {
    return videoExporter.inspect(filePath: filePath)
  }

  func exportVideo(request: ExportVideoRequest) async throws -> RecordedFileOutput {
    return try await videoExporter.export(request: request) { progress in
      Task { @MainActor in
        try? await self.eventApi.onCameraEvent(
          event: CameraEvent(
            type: .postExportProgress,
            message: "Exporting video...",
            sessionId: request.sessionId,
            exportProgress: progress
          )
        )
      }
    }
  }

  func cancelExport() async throws {
    videoExporter.cancel()
  }

  func shareFile(filePath: String, mimeType: String) async throws -> Bool {
    let url = URL(fileURLWithPath: filePath)
    guard FileManager.default.fileExists(atPath: filePath) else { return false }
    return await MainActor.run {
      guard let root = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .flatMap({ $0.windows })
        .first(where: { $0.isKeyWindow })?.rootViewController else {
        return false
      }
      let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
      root.present(vc, animated: true)
      return true
    }
  }

  func openPlaybackTexture(filePath: String) async throws -> PlaybackSessionInfo {
    return try playbackController.open(filePath: filePath)
  }

  func setPlaybackPlaying(playing: Bool) async throws {
    playbackController.setPlaying(playing)
  }

  func seekPlayback(positionMs: Int64) async throws {
    playbackController.seek(toMs: positionMs)
  }

  func closePlaybackTexture() async throws {
    playbackController.close()
  }

  private func mapAVStatus(_ status: AVAuthorizationStatus) -> PermissionState {
    switch status {
    case .authorized:
      return .granted
    case .notDetermined:
      return .denied
    case .denied:
      return .permanentlyDenied
    case .restricted:
      return .restricted
    @unknown default:
      return .denied
    }
  }

  private func mapPhotosStatus(_ status: PHAuthorizationStatus) -> PermissionState {
    switch status {
    case .authorized, .limited:
      return .granted
    case .notDetermined:
      return .denied
    case .denied:
      return .permanentlyDenied
    case .restricted:
      return .restricted
    @unknown default:
      return .denied
    }
  }
}
