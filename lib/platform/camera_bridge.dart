import 'dart:async';
import 'camera_api.g.dart';

/// Abstraction over Pigeon HostApi + FlutterApi event stream so tests can fake
/// native hardware responses cleanly.
abstract interface class CameraPlatformBridge {
  Stream<CameraEvent> get events;

  Future<PermissionSnapshot> checkPermissions();
  Future<PermissionSnapshot> requestCameraAndMicPermissions();
  Future<bool> openAppSettings();
  Future<DeviceCapabilities> probeCapabilities();
  Future<DryRunResult> runDualDryRun(String cameraId, VideoCodecType codec);
  Future<PreviewSessionInfo> startPreview({String? cameraId});
  Future<void> stopPreview();
  Future<PreviewSessionInfo> switchCamera(String cameraId);
  Future<void> setTargetFps(int fps);
  Future<void> applyManualControls(ManualControlsConfig controls);
  Future<void> applyColorLook(ColorLookConfig look);
  Future<void> triggerTapToFocus(double normalizedX, double normalizedY);
  Future<void> updateLiveCrop(CropWindowConfig crop);
  Future<StorageStatus> getStorageStatus(int totalBitrateBps);
  Future<int> getBatteryPercent();
  Future<String> startRecording(RecordingConfig config);
  Future<void> pauseRecording();
  Future<void> resumeRecording();
  Future<RecordingSessionResult> stopRecording();
  Future<RecordedFileOutput> runTierCPostExport(PostExportRequest request);
  Future<void> cancelTierCPostExport();
  Future<VideoFileInspection> inspectVideoFile(String filePath);
  Future<RecordedFileOutput> exportVideo(ExportVideoRequest request);
  Future<void> cancelExport();
  Future<bool> shareFile(String filePath, String mimeType);
  Future<PlaybackSessionInfo> openPlaybackTexture(String filePath);
  Future<void> setPlaybackPlaying(bool playing);
  Future<void> seekPlayback(int positionMs);
  Future<void> closePlaybackTexture();
  void dispose();
}

class PigeonCameraBridge implements CameraPlatformBridge, CameraEventFlutterApi {
  PigeonCameraBridge({CameraHostApi? hostApi})
      : _hostApi = hostApi ?? CameraHostApi() {
    CameraEventFlutterApi.setUp(this);
  }

  final CameraHostApi _hostApi;
  final StreamController<CameraEvent> _eventController =
      StreamController<CameraEvent>.broadcast();

  @override
  Stream<CameraEvent> get events => _eventController.stream;

  @override
  void onCameraEvent(CameraEvent event) {
    if (!_eventController.isClosed) {
      _eventController.add(event);
    }
  }

  @override
  Future<PermissionSnapshot> checkPermissions() => _hostApi.checkPermissions();

  @override
  Future<PermissionSnapshot> requestCameraAndMicPermissions() =>
      _hostApi.requestCameraAndMicPermissions();

  @override
  Future<bool> openAppSettings() => _hostApi.openAppSettings();

  @override
  Future<DeviceCapabilities> probeCapabilities() => _hostApi.probeCapabilities();

  @override
  Future<DryRunResult> runDualDryRun(String cameraId, VideoCodecType codec) =>
      _hostApi.runDualDryRun(cameraId, codec);

  @override
  Future<PreviewSessionInfo> startPreview({String? cameraId}) =>
      _hostApi.startPreview(cameraId);

  @override
  Future<void> stopPreview() => _hostApi.stopPreview();

  @override
  Future<PreviewSessionInfo> switchCamera(String cameraId) =>
      _hostApi.switchCamera(cameraId);

  @override
  Future<void> setTargetFps(int fps) => _hostApi.setTargetFps(fps);

  @override
  Future<void> applyManualControls(ManualControlsConfig controls) =>
      _hostApi.applyManualControls(controls);

  @override
  Future<void> applyColorLook(ColorLookConfig look) =>
      _hostApi.applyColorLook(look);

  @override
  Future<void> triggerTapToFocus(double normalizedX, double normalizedY) =>
      _hostApi.triggerTapToFocus(normalizedX, normalizedY);

  @override
  Future<void> updateLiveCrop(CropWindowConfig crop) =>
      _hostApi.updateLiveCrop(crop);

  @override
  Future<StorageStatus> getStorageStatus(int totalBitrateBps) =>
      _hostApi.getStorageStatus(totalBitrateBps);

  @override
  Future<int> getBatteryPercent() => _hostApi.getBatteryPercent();

  @override
  Future<String> startRecording(RecordingConfig config) =>
      _hostApi.startRecording(config);

  @override
  Future<void> pauseRecording() => _hostApi.pauseRecording();

  @override
  Future<void> resumeRecording() => _hostApi.resumeRecording();

  @override
  Future<RecordingSessionResult> stopRecording() => _hostApi.stopRecording();

  @override
  Future<RecordedFileOutput> runTierCPostExport(PostExportRequest request) =>
      _hostApi.runTierCPostExport(request);

  @override
  Future<void> cancelTierCPostExport() => _hostApi.cancelTierCPostExport();

  @override
  Future<VideoFileInspection> inspectVideoFile(String filePath) =>
      _hostApi.inspectVideoFile(filePath);

  @override
  Future<RecordedFileOutput> exportVideo(ExportVideoRequest request) =>
      _hostApi.exportVideo(request);

  @override
  Future<void> cancelExport() => _hostApi.cancelExport();

  @override
  Future<bool> shareFile(String filePath, String mimeType) =>
      _hostApi.shareFile(filePath, mimeType);

  @override
  Future<PlaybackSessionInfo> openPlaybackTexture(String filePath) =>
      _hostApi.openPlaybackTexture(filePath);

  @override
  Future<void> setPlaybackPlaying(bool playing) =>
      _hostApi.setPlaybackPlaying(playing);

  @override
  Future<void> seekPlayback(int positionMs) =>
      _hostApi.seekPlayback(positionMs);

  @override
  Future<void> closePlaybackTexture() => _hostApi.closePlaybackTexture();

  @override
  void dispose() {
    CameraEventFlutterApi.setUp(null);
    _eventController.close();
  }
}
