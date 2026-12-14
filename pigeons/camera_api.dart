import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/platform/camera_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut:
        'android/app/src/main/kotlin/com/creatorlens/app/CameraApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.creatorlens.app'),
    swiftOut: 'ios/Runner/CameraApi.g.swift',
    swiftOptions: SwiftOptions(),
  ),
)
enum PermissionState {
  granted,
  denied,
  permanentlyDenied,
  restricted,
}

class PermissionSnapshot {
  PermissionSnapshot({
    required this.camera,
    required this.microphone,
    required this.photosAddOnly,
  });

  PermissionState camera;
  PermissionState microphone;
  PermissionState photosAddOnly;
}

enum LensFacing {
  back,
  front,
  external,
}

enum LensType {
  ultraWide,
  wide,
  telephoto,
  unknown,
}

enum HardwareLevel {
  legacy,
  limited,
  full,
  level3,
  external,
  unknown,
}

enum DualRecordingTier {
  tierA,
  tierB,
  tierC,
  tierD,
  unverified,
}

enum RecordingOutputMode {
  dual,
  landscapeOnly,
  portraitOnly,
  square,
  customCrop,
}

enum ThermalLevel {
  nominal,
  moderate,
  serious,
  critical,
}

enum AudioRouteType {
  builtIn,
  wired,
  usb,
  bluetooth,
  unknown,
}

enum VideoCodecType {
  h264,
  hevc,
}

enum WhiteBalancePreset {
  auto,
  daylight,
  cloudy,
  tungsten,
  fluorescent,
  kelvin,
}

enum StabilizationMode {
  off,
  eis,
  ois,
}

class SizeDto {
  SizeDto({required this.width, required this.height});
  int width;
  int height;
}

class FpsRangeDto {
  FpsRangeDto({required this.minFps, required this.maxFps});
  int minFps;
  int maxFps;
}

class RangeDoubleDto {
  RangeDoubleDto({required this.min, required this.max});
  double min;
  double max;
}

class RangeIntDto {
  RangeIntDto({required this.min, required this.max});
  int min;
  int max;
}

class CameraLensInfo {
  CameraLensInfo({
    required this.id,
    required this.facing,
    required this.lensType,
    required this.hardwareLevel,
    required this.isLogicalMultiCam,
    required this.physicalCameraIds,
    required this.supportedVideoSizes,
    required this.supportedFpsRanges,
    required this.highSpeedFpsRanges,
    required this.supportsManualExposure,
    this.isoRange,
    this.exposureTimeNsRange,
    required this.supportsManualFocus,
    this.minFocusDistanceDiopters,
    required this.supportsOis,
    required this.supportsEis,
    required this.supportsAppleLog,
    required this.supportsHdr10Bit,
    required this.zoomRange,
    required this.hasFlash,
    this.evRange,
  });

  String id;
  LensFacing facing;
  LensType lensType;
  HardwareLevel hardwareLevel;
  bool isLogicalMultiCam;
  List<String> physicalCameraIds;
  List<SizeDto> supportedVideoSizes;
  List<FpsRangeDto> supportedFpsRanges;
  List<FpsRangeDto> highSpeedFpsRanges;
  bool supportsManualExposure;
  RangeIntDto? isoRange;
  RangeIntDto? exposureTimeNsRange;
  bool supportsManualFocus;
  double? minFocusDistanceDiopters;
  bool supportsOis;
  bool supportsEis;
  bool supportsAppleLog;
  bool supportsHdr10Bit;
  RangeDoubleDto zoomRange;
  bool hasFlash;
  RangeDoubleDto? evRange;
}

class VideoEncoderCapability {
  VideoEncoderCapability({
    required this.codecName,
    required this.mimeType,
    required this.isHardwareAccelerated,
    required this.maxWidth,
    required this.maxHeight,
    required this.maxFpsAt1080p,
    required this.maxFpsAt4k,
    required this.maxConcurrentInstances,
  });

  String codecName;
  String mimeType;
  bool isHardwareAccelerated;
  int maxWidth;
  int maxHeight;
  int maxFpsAt1080p;
  int maxFpsAt4k;
  int maxConcurrentInstances;
}

class AudioInputInfo {
  AudioInputInfo({
    required this.id,
    required this.name,
    required this.routeType,
    required this.isLowQualityCallAudio,
    required this.maxChannelCount,
    required this.supportedSampleRates,
  });

  String id;
  String name;
  AudioRouteType routeType;
  bool isLowQualityCallAudio;
  int maxChannelCount;
  List<int> supportedSampleRates;
}

class DeviceCapabilities {
  DeviceCapabilities({
    required this.platform,
    required this.deviceModel,
    required this.osVersion,
    required this.appVersion,
    required this.lenses,
    required this.videoEncoders,
    required this.audioInputs,
    required this.supportsConcurrentCameras,
    required this.supportsPauseResume,
    required this.probedDualTier,
    required this.dualTierVerifiedByDryRun,
    required this.dualTierReason,
    required this.probeNotes,
    required this.probedAtEpochMs,
  });

  String platform;
  String deviceModel;
  String osVersion;
  String appVersion;
  List<CameraLensInfo> lenses;
  List<VideoEncoderCapability> videoEncoders;
  List<AudioInputInfo> audioInputs;
  bool supportsConcurrentCameras;
  bool supportsPauseResume;
  DualRecordingTier probedDualTier;
  bool dualTierVerifiedByDryRun;
  String dualTierReason;
  List<String> probeNotes;
  int probedAtEpochMs;
}

class PreviewSessionInfo {
  PreviewSessionInfo({
    required this.textureId,
    required this.cameraId,
    required this.previewWidth,
    required this.previewHeight,
    required this.sensorOrientationDegrees,
    required this.isFrontFacing,
    this.portraitTextureId,
    this.portraitPreviewWidth,
    this.portraitPreviewHeight,
    this.landscapeTextureId,
    this.landscapePreviewWidth,
    this.landscapePreviewHeight,
    this.sourceAspectRatio,
  });

  int textureId;
  String cameraId;
  int previewWidth;
  int previewHeight;
  int sensorOrientationDegrees;
  bool isFrontFacing;
  int? portraitTextureId;
  int? portraitPreviewWidth;
  int? portraitPreviewHeight;
  int? landscapeTextureId;
  int? landscapePreviewWidth;
  int? landscapePreviewHeight;
  double? sourceAspectRatio;
}

class ManualControlsConfig {
  ManualControlsConfig({
    required this.zoomRatio,
    required this.autoFocus,
    required this.focusDistanceNormalized,
    required this.afLock,
    required this.aeLock,
    required this.evCompensation,
    required this.autoExposure,
    required this.iso,
    required this.shutterNs,
    required this.wbPreset,
    required this.wbKelvin,
    required this.stabilization,
    required this.torchEnabled,
    required this.mirrorFrontPreview,
    required this.focusPeakingEnabled,
    required this.zebrasEnabled,
    required this.zebraThreshold,
    required this.histogramEnabled,
  });

  double zoomRatio;
  bool autoFocus;
  double focusDistanceNormalized;
  bool afLock;
  bool aeLock;
  double evCompensation;
  bool autoExposure;
  int iso;
  int shutterNs;
  WhiteBalancePreset wbPreset;
  int wbKelvin;
  StabilizationMode stabilization;
  bool torchEnabled;
  bool mirrorFrontPreview;
  bool focusPeakingEnabled;
  bool zebrasEnabled;
  double zebraThreshold;
  bool histogramEnabled;
}

class ColorLookConfig {
  ColorLookConfig({
    required this.lookId,
    required this.exposure,
    required this.contrast,
    required this.saturation,
    required this.temperature,
    required this.tint,
    required this.highlights,
    required this.shadows,
    required this.whites,
    required this.blacks,
    required this.sharpness,
    required this.lutIntensity,
    required this.splitPreviewPosition,
    required this.bakeIntoRecording,
    required this.lutSize,
    this.lutRgbaBytes,
  });

  String lookId;
  double exposure;
  double contrast;
  double saturation;
  double temperature;
  double tint;
  double highlights;
  double shadows;
  double whites;
  double blacks;
  double sharpness;
  double lutIntensity;
  double splitPreviewPosition; // 1.0 = full graded, 0.5 = 50/50 split
  bool bakeIntoRecording;
  int lutSize; // 0 when no LUT, or 17 / 33 / 65
  Uint8List? lutRgbaBytes;
}

class CropWindowConfig {
  CropWindowConfig({
    required this.centerX,
    required this.centerY,
    required this.zoom,
    required this.targetAspectRatio,
    this.isLandscapeTarget = false,
  });

  double centerX;
  double centerY;
  double zoom;
  double targetAspectRatio;
  bool isLandscapeTarget;
}

class DryRunResult {
  DryRunResult({
    required this.verifiedTier,
    required this.tier60FpsSupported,
    required this.reason,
    required this.notes,
  });

  DualRecordingTier verifiedTier;
  bool tier60FpsSupported;
  String reason;
  List<String> notes;
}

class RecordingConfig {
  RecordingConfig({
    required this.sessionId,
    required this.cameraId,
    required this.outputMode,
    required this.dualTier,
    required this.width,
    required this.height,
    required this.secondaryWidth,
    required this.secondaryHeight,
    required this.fps,
    required this.codec,
    required this.videoBitrateBps,
    required this.secondaryVideoBitrateBps,
    required this.audioSampleRate,
    required this.audioBitrateBps,
    required this.enableAudio,
    required this.saveToGallery,
    required this.initialCrop,
    this.landscapeInitialCrop,
  });

  String sessionId;
  String cameraId;
  RecordingOutputMode outputMode;
  DualRecordingTier dualTier;
  int width;
  int height;
  int secondaryWidth;
  int secondaryHeight;
  int fps;
  VideoCodecType codec;
  int videoBitrateBps;
  int secondaryVideoBitrateBps;
  int audioSampleRate;
  int audioBitrateBps;
  bool enableAudio;
  bool saveToGallery;
  CropWindowConfig initialCrop;
  CropWindowConfig? landscapeInitialCrop;
}

class RecordedFileOutput {
  RecordedFileOutput({
    required this.role,
    required this.filePath,
    this.galleryUri,
    required this.width,
    required this.height,
    required this.durationMs,
    required this.fileSizeBytes,
    required this.codec,
    required this.savedToGallery,
    this.measuredFps,
  });

  String role;
  String filePath;
  String? galleryUri;
  int width;
  int height;
  int durationMs;
  int fileSizeBytes;
  VideoCodecType codec;
  bool savedToGallery;
  double? measuredFps;
}

class RecordingSessionResult {
  RecordingSessionResult({
    required this.sessionId,
    required this.outputs,
    this.cropPathJson,
    required this.requiresPostExport,
    this.errorMessage,
  });

  String sessionId;
  List<RecordedFileOutput> outputs;
  String? cropPathJson;
  bool requiresPostExport;
  String? errorMessage;
}

class PostExportRequest {
  PostExportRequest({
    required this.sessionId,
    required this.sourceFilePath,
    required this.targetWidth,
    required this.targetHeight,
    required this.videoBitrateBps,
    required this.codec,
    required this.crop,
    required this.saveToGallery,
  });

  String sessionId;
  String sourceFilePath;
  int targetWidth;
  int targetHeight;
  int videoBitrateBps;
  VideoCodecType codec;
  CropWindowConfig crop;
  bool saveToGallery;
}

class ExportVideoRequest {
  ExportVideoRequest({
    required this.sessionId,
    required this.sourceFilePath,
    required this.outputFileName,
    required this.copyBitExact,
    required this.applyLook,
    required this.look,
    required this.targetWidth,
    required this.targetHeight,
    required this.videoBitrateBps,
    required this.codec,
    required this.saveToGallery,
  });

  String sessionId;
  String sourceFilePath;
  String outputFileName;
  bool copyBitExact;
  bool applyLook;
  ColorLookConfig look;
  int targetWidth;
  int targetHeight;
  int videoBitrateBps;
  VideoCodecType codec;
  bool saveToGallery;
}

class VideoFileInspection {
  VideoFileInspection({
    required this.filePath,
    required this.exists,
    required this.isPlayable,
    required this.width,
    required this.height,
    required this.durationMs,
    required this.fileSizeBytes,
  });

  String filePath;
  bool exists;
  bool isPlayable;
  int width;
  int height;
  int durationMs;
  int fileSizeBytes;
}

class PlaybackSessionInfo {
  PlaybackSessionInfo({
    required this.textureId,
    required this.width,
    required this.height,
    required this.durationMs,
  });

  int textureId;
  int width;
  int height;
  int durationMs;
}

class StorageStatus {
  StorageStatus({
    required this.availableBytes,
    required this.estimatedRemainingSeconds,
    required this.isLowSpace,
    required this.isCriticalSpace,
  });

  int availableBytes;
  int estimatedRemainingSeconds;
  bool isLowSpace;
  bool isCriticalSpace;
}

enum CameraEventType {
  previewStarted,
  previewStopped,
  cameraError,
  permissionChanged,
  recordingStarting,
  recordingStarted,
  recordingPaused,
  recordingResumed,
  recordingStopped,
  recordingError,
  storageWarning,
  audioLevel,
  histogramData,
  levelAngle,
  thermalChanged,
  batteryWarning,
  hardwareShutterPressed,
  postExportProgress,
  postExportCompleted,
  postExportFailed,
}

class CameraEvent {
  CameraEvent({
    required this.type,
    required this.message,
    this.cameraId,
    this.sessionId,
    this.audioLevelDb,
    this.recordingResult,
    this.storageStatus,
    this.histogramBins,
    this.levelDegrees,
    this.thermalLevel,
    this.batteryPercent,
    this.exportProgress,
    this.exportedOutput,
  });

  CameraEventType type;
  String message;
  String? cameraId;
  String? sessionId;
  double? audioLevelDb;
  RecordingSessionResult? recordingResult;
  StorageStatus? storageStatus;
  List<double>? histogramBins;
  double? levelDegrees;
  ThermalLevel? thermalLevel;
  int? batteryPercent;
  double? exportProgress;
  RecordedFileOutput? exportedOutput;
}

@HostApi()
abstract class CameraHostApi {
  @async
  PermissionSnapshot checkPermissions();

  @async
  PermissionSnapshot requestCameraAndMicPermissions();

  @async
  bool openAppSettings();

  @async
  DeviceCapabilities probeCapabilities();

  @async
  DryRunResult runDualDryRun(String cameraId, VideoCodecType codec);

  @async
  PreviewSessionInfo startPreview(String? cameraId);

  @async
  void stopPreview();

  @async
  PreviewSessionInfo switchCamera(String cameraId);

  @async
  void setTargetFps(int fps);

  @async
  void applyManualControls(ManualControlsConfig controls);

  @async
  void applyColorLook(ColorLookConfig look);

  @async
  void triggerTapToFocus(double normalizedX, double normalizedY);

  @async
  void updateLiveCrop(CropWindowConfig crop);

  @async
  StorageStatus getStorageStatus(int totalBitrateBps);

  @async
  int getBatteryPercent();

  @async
  String startRecording(RecordingConfig config);

  @async
  void pauseRecording();

  @async
  void resumeRecording();

  @async
  RecordingSessionResult stopRecording();

  @async
  RecordedFileOutput runTierCPostExport(PostExportRequest request);

  @async
  void cancelTierCPostExport();

  @async
  VideoFileInspection inspectVideoFile(String filePath);

  @async
  RecordedFileOutput exportVideo(ExportVideoRequest request);

  @async
  void cancelExport();

  @async
  bool shareFile(String filePath, String mimeType);

  @async
  PlaybackSessionInfo openPlaybackTexture(String filePath);

  @async
  void setPlaybackPlaying(bool playing);

  @async
  void seekPlayback(int positionMs);

  @async
  void closePlaybackTexture();
}

@FlutterApi()
abstract class CameraEventFlutterApi {
  void onCameraEvent(CameraEvent event);
}
