import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/bitrate_estimator.dart';
import '../core/utils/lut_storage.dart';
import '../core/utils/user_facing_messages.dart';
import '../data/db/app_database.dart';
import '../data/repositories/capability_cache_repository.dart';
import '../data/repositories/preset_repository.dart';
import '../data/repositories/session_repository.dart';
import '../features/camera/overlays/guides_overlay.dart';
import '../features/color_grading/built_in_looks.dart';
import '../features/dual_recording/dual_tier_resolver.dart';
import '../features/pro_controls/video_format_resolver.dart';
import '../platform/camera_api.g.dart';
import '../platform/camera_bridge.dart';
import '../platform/lut_file_picker.dart';

enum CaptureMode {
  dual('Record Both Formats', RecordingOutputMode.dual),
  landscape('YouTube Format (16:9)', RecordingOutputMode.landscapeOnly),
  portrait('Reels & Shorts Format (9:16)', RecordingOutputMode.portraitOnly),
  square('Square Format (1:1)', RecordingOutputMode.square),
  custom('Custom Frame', RecordingOutputMode.customCrop);

  const CaptureMode(this.label, this.outputMode);
  final String label;
  final RecordingOutputMode outputMode;
}

enum SafeAreaGuideType {
  off('Off'),
  reelsShorts('Reels & Shorts'),
  youtube('YouTube');

  const SafeAreaGuideType(this.label);
  final String label;
}

enum RecordingLifecycleState {
  idle,
  starting,
  recording,
  paused,
  stopping,
}

ManualControlsConfig defaultManualControls() {
  return ManualControlsConfig(
    zoomRatio: 1.0,
    autoFocus: true,
    focusDistanceNormalized: 0.0,
    afLock: false,
    aeLock: false,
    evCompensation: 0.0,
    autoExposure: true,
    iso: 200,
    shutterNs: 16666667,
    wbPreset: WhiteBalancePreset.auto,
    wbKelvin: 5500,
    stabilization: StabilizationMode.off,
    torchEnabled: false,
    mirrorFrontPreview: false,
    focusPeakingEnabled: false,
    zebrasEnabled: false,
    zebraThreshold: 0.92,
    histogramEnabled: false,
  );
}

final cameraBridgeProvider = Provider<CameraPlatformBridge>((ref) {
  final bridge = PigeonCameraBridge();
  ref.onDispose(bridge.dispose);
  return bridge;
});

final lutFilePickerProvider = Provider<LutFilePicker>((ref) {
  return MethodChannelLutFilePicker();
});

final lutStorageProvider = Provider<LutStorage>((ref) {
  return LutStorage();
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final capabilityCacheRepoProvider = Provider<CapabilityCacheRepository>((ref) {
  return CapabilityCacheRepository(ref.watch(appDatabaseProvider));
});

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  return SessionRepository(ref.watch(appDatabaseProvider));
});

final presetRepositoryProvider = Provider<PresetRepository>((ref) {
  return PresetRepository(ref.watch(appDatabaseProvider));
});

final sessionsStreamProvider = StreamProvider<List<RecordingSession>>((ref) {
  return ref.watch(sessionRepositoryProvider).watchSessions();
});

final colorPresetsStreamProvider = StreamProvider<List<ColorPreset>>((ref) {
  return ref.watch(presetRepositoryProvider).watchColorPresets();
});

final recordingPresetsStreamProvider =
    StreamProvider<List<RecordingPreset>>((ref) {
  return ref.watch(presetRepositoryProvider).watchRecordingPresets();
});

class PermissionsNotifier extends AsyncNotifier<PermissionSnapshot> {
  @override
  Future<PermissionSnapshot> build() {
    return ref.watch(cameraBridgeProvider).checkPermissions();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(cameraBridgeProvider).checkPermissions(),
    );
  }

  Future<PermissionSnapshot> requestCameraAndMic() async {
    final snapshot = await ref
        .read(cameraBridgeProvider)
        .requestCameraAndMicPermissions();
    state = AsyncData(snapshot);
    return snapshot;
  }

  Future<bool> openSettings() {
    return ref.read(cameraBridgeProvider).openAppSettings();
  }
}

final permissionsProvider =
    AsyncNotifierProvider<PermissionsNotifier, PermissionSnapshot>(
  PermissionsNotifier.new,
);

class TeleprompterState {
  const TeleprompterState({
    this.enabled = false,
    this.scriptText =
        'Welcome to CreatorLENS.\nShoot once, publish everywhere.\nTap to pause scroll anytime.',
    this.scrollSpeed = 1.0,
    this.fontSize = 20.0,
    this.lineHeight = 1.4,
    this.mirror = false,
    this.opacity = 0.78,
    this.isScrolling = false,
    this.topOffsetFraction = 0.14,
  });

  final bool enabled;
  final String scriptText;
  final double scrollSpeed;
  final double fontSize;
  final double lineHeight;
  final bool mirror;
  final double opacity;
  final bool isScrolling;
  final double topOffsetFraction;

  TeleprompterState copyWith({
    bool? enabled,
    String? scriptText,
    double? scrollSpeed,
    double? fontSize,
    double? lineHeight,
    bool? mirror,
    double? opacity,
    bool? isScrolling,
    double? topOffsetFraction,
  }) {
    return TeleprompterState(
      enabled: enabled ?? this.enabled,
      scriptText: scriptText ?? this.scriptText,
      scrollSpeed: scrollSpeed ?? this.scrollSpeed,
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
      mirror: mirror ?? this.mirror,
      opacity: opacity ?? this.opacity,
      isScrolling: isScrolling ?? this.isScrolling,
      topOffsetFraction: topOffsetFraction ?? this.topOffsetFraction,
    );
  }
}

class TeleprompterNotifier extends Notifier<TeleprompterState> {
  @override
  TeleprompterState build() => const TeleprompterState();

  void update(TeleprompterState Function(TeleprompterState) fn) {
    state = fn(state);
  }
}

final teleprompterProvider =
    NotifierProvider<TeleprompterNotifier, TeleprompterState>(
  TeleprompterNotifier.new,
);

class CameraEngineState {
  CameraEngineState({
    this.isInitializing = false,
    this.isRunningDryRun = false,
    this.permissions,
    this.capabilities,
    this.preview,
    this.storageStatus,
    this.batteryPercent,
    this.selectedResolution = VideoResolutionOption.p1080,
    this.selectedFps = 30,
    this.selectedCodec = VideoCodecType.h264,
    this.customVideoBitrateBps,
    this.formatNotice,
    this.selectedDualTierOverride,
    this.dryRunResult,
    this.upscaleTierBPortrait = false,
    this.cropCenterX = 0.5,
    this.cropCenterY = 0.5,
    this.cropZoom = 1.0,
    this.landscapeCropCenterX = 0.5,
    this.landscapeCropCenterY = 0.5,
    this.landscapeCropZoom = 1.0,
    this.customAspectRatio = 0.8,
    this.thermalLevel = ThermalLevel.nominal,
    this.thermalWarningMessage,
    this.tierCExportProgress,
    this.countdownSeconds = 0,
    this.countdownRemaining,
    this.remoteShutterEnabled = true,
    this.safeAreaGuide = SafeAreaGuideType.off,
    this.recoveredSessionCount = 0,
    this.colorGrade = const ColorGradeState(),
    ManualControlsConfig? manualControls,
    this.gridType = CompositionGridType.off,
    this.showLevelIndicator = false,
    this.histogramBins = const [],
    this.levelDegrees = 0.0,
    this.lastFocusTap,
    this.recordingState = RecordingLifecycleState.idle,
    this.activeSessionId,
    this.recordingElapsed = Duration.zero,
    this.audioLevelDb = -60.0,
    this.lastRecordingResult,
    this.errorMessage,
    this.lastEvent,
  }) : manualControls = manualControls ?? defaultManualControls();

  final bool isInitializing;
  final bool isRunningDryRun;
  final PermissionSnapshot? permissions;
  final DeviceCapabilities? capabilities;
  final PreviewSessionInfo? preview;
  final StorageStatus? storageStatus;
  final int? batteryPercent;
  final VideoResolutionOption selectedResolution;
  final int selectedFps;
  final VideoCodecType selectedCodec;
  final int? customVideoBitrateBps;
  final String? formatNotice;
  final DualRecordingTier? selectedDualTierOverride;
  final DryRunResult? dryRunResult;
  final bool upscaleTierBPortrait;
  final double cropCenterX;
  final double cropCenterY;
  final double cropZoom;
  final double landscapeCropCenterX;
  final double landscapeCropCenterY;
  final double landscapeCropZoom;
  final double customAspectRatio;
  final ThermalLevel thermalLevel;
  final String? thermalWarningMessage;
  final double? tierCExportProgress;
  final int countdownSeconds;
  final int? countdownRemaining;
  final bool remoteShutterEnabled;
  final SafeAreaGuideType safeAreaGuide;
  final int recoveredSessionCount;
  final ColorGradeState colorGrade;
  final ManualControlsConfig manualControls;
  final CompositionGridType gridType;
  final bool showLevelIndicator;
  final List<double> histogramBins;
  final double levelDegrees;
  final Offset? lastFocusTap;
  final RecordingLifecycleState recordingState;
  final String? activeSessionId;
  final Duration recordingElapsed;
  final double audioLevelDb;
  final RecordingSessionResult? lastRecordingResult;
  final String? errorMessage;
  final CameraEvent? lastEvent;

  bool get isRecordingActive =>
      recordingState == RecordingLifecycleState.starting ||
      recordingState == RecordingLifecycleState.recording ||
      recordingState == RecordingLifecycleState.paused ||
      recordingState == RecordingLifecycleState.stopping;

  bool get isLowBattery => batteryPercent != null && batteryPercent! >= 0 && batteryPercent! <= 15;

  DualRecordingTier get maxVerifiedDualTier =>
      dryRunResult?.verifiedTier ??
      capabilities?.probedDualTier ??
      DualRecordingTier.unverified;

  DualRecordingTier get activeDualTier {
    final override = selectedDualTierOverride;
    if (override != null &&
        DualTierResolver.isTierAllowed(
          maxVerifiedTier: maxVerifiedDualTier,
          requestedTier: override,
        )) {
      return override;
    }
    return maxVerifiedDualTier;
  }

  bool get isDualVerified =>
      (capabilities?.dualTierVerifiedByDryRun ?? false) || dryRunResult != null;

  CameraLensInfo? get activeLens {
    final caps = capabilities;
    if (caps == null || caps.lenses.isEmpty) return null;
    final camId = preview?.cameraId;
    if (camId != null) {
      for (final lens in caps.lenses) {
        if (lens.id == camId) return lens;
      }
    }
    return caps.lenses.first;
  }

  List<CameraLensInfo> get lensesForCurrentFacing {
    final caps = capabilities;
    final active = activeLens;
    if (caps == null || active == null) return const [];
    return caps.lenses.where((l) => l.facing == active.facing).toList();
  }

  VerifiedFormatMatrix? get verifiedFormats {
    final lens = activeLens;
    final caps = capabilities;
    if (lens == null || caps == null) return null;
    return VideoFormatResolver.resolve(
      lens: lens,
      encoders: caps.videoEncoders,
      selectedResolution: selectedResolution,
      selectedCodec: selectedCodec,
    );
  }

  int get effectiveVideoBitrateBps =>
      customVideoBitrateBps ??
      BitrateEstimator.recommendedVideoBitrateBps(
        width: selectedResolution.width,
        height: selectedResolution.height,
        fps: selectedFps,
        codec: selectedCodec,
      );

  int effectiveSecondaryBitrateBps(DualOutputPlan plan) {
    if (plan.secondaryWidth <= 0 || plan.secondaryHeight <= 0) return 0;
    return BitrateEstimator.recommendedVideoBitrateBps(
      width: plan.secondaryWidth,
      height: plan.secondaryHeight,
      fps: selectedFps,
      codec: selectedCodec,
    );
  }

  int get effectiveTotalBitrateBps =>
      effectiveVideoBitrateBps + BitrateEstimator.defaultAudioBitrateBps;

  int totalBitrateForMode(CaptureMode mode) {
    final plan = DualTierResolver.resolvePlan(
      effectiveTier: activeDualTier,
      outputMode: mode.outputMode,
      selectedWidth: selectedResolution.width,
      selectedHeight: selectedResolution.height,
      upscaleTierBPortrait: upscaleTierBPortrait,
      customAspectRatio: customAspectRatio,
    );
    final primaryBitrate = customVideoBitrateBps ??
        BitrateEstimator.recommendedVideoBitrateBps(
          width: plan.primaryWidth,
          height: plan.primaryHeight,
          fps: selectedFps,
          codec: selectedCodec,
        );
    final secondaryBitrate =
        (mode == CaptureMode.dual && !plan.requiresPostExport)
            ? effectiveSecondaryBitrateBps(plan)
            : 0;
    return primaryBitrate +
        secondaryBitrate +
        BitrateEstimator.defaultAudioBitrateBps;
  }

  double targetAspectForMode(CaptureMode mode) {
    return switch (mode) {
      CaptureMode.dual || CaptureMode.portrait => 9.0 / 16.0,
      CaptureMode.landscape => 16.0 / 9.0,
      CaptureMode.square => 1.0,
      CaptureMode.custom => customAspectRatio,
    };
  }

  CameraEngineState copyWith({
    bool? isInitializing,
    bool? isRunningDryRun,
    PermissionSnapshot? permissions,
    DeviceCapabilities? capabilities,
    PreviewSessionInfo? preview,
    bool clearPreview = false,
    StorageStatus? storageStatus,
    int? batteryPercent,
    VideoResolutionOption? selectedResolution,
    int? selectedFps,
    VideoCodecType? selectedCodec,
    int? customVideoBitrateBps,
    bool clearCustomBitrate = false,
    String? formatNotice,
    bool clearFormatNotice = false,
    DualRecordingTier? selectedDualTierOverride,
    bool clearDualOverride = false,
    DryRunResult? dryRunResult,
    bool? upscaleTierBPortrait,
    double? cropCenterX,
    double? cropCenterY,
    double? cropZoom,
    double? landscapeCropCenterX,
    double? landscapeCropCenterY,
    double? landscapeCropZoom,
    double? customAspectRatio,
    ThermalLevel? thermalLevel,
    String? thermalWarningMessage,
    bool clearThermalWarning = false,
    double? tierCExportProgress,
    bool clearTierCProgress = false,
    int? countdownSeconds,
    int? countdownRemaining,
    bool clearCountdown = false,
    bool? remoteShutterEnabled,
    SafeAreaGuideType? safeAreaGuide,
    int? recoveredSessionCount,
    ColorGradeState? colorGrade,
    ManualControlsConfig? manualControls,
    CompositionGridType? gridType,
    bool? showLevelIndicator,
    List<double>? histogramBins,
    double? levelDegrees,
    Offset? lastFocusTap,
    bool clearFocusTap = false,
    RecordingLifecycleState? recordingState,
    String? activeSessionId,
    bool clearSessionId = false,
    Duration? recordingElapsed,
    double? audioLevelDb,
    RecordingSessionResult? lastRecordingResult,
    String? errorMessage,
    bool clearError = false,
    CameraEvent? lastEvent,
  }) {
    return CameraEngineState(
      isInitializing: isInitializing ?? this.isInitializing,
      isRunningDryRun: isRunningDryRun ?? this.isRunningDryRun,
      permissions: permissions ?? this.permissions,
      capabilities: capabilities ?? this.capabilities,
      preview: clearPreview ? null : (preview ?? this.preview),
      storageStatus: storageStatus ?? this.storageStatus,
      batteryPercent: batteryPercent ?? this.batteryPercent,
      selectedResolution: selectedResolution ?? this.selectedResolution,
      selectedFps: selectedFps ?? this.selectedFps,
      selectedCodec: selectedCodec ?? this.selectedCodec,
      customVideoBitrateBps: clearCustomBitrate
          ? null
          : (customVideoBitrateBps ?? this.customVideoBitrateBps),
      formatNotice:
          clearFormatNotice ? null : (formatNotice ?? this.formatNotice),
      selectedDualTierOverride: clearDualOverride
          ? null
          : (selectedDualTierOverride ?? this.selectedDualTierOverride),
      dryRunResult: dryRunResult ?? this.dryRunResult,
      upscaleTierBPortrait: upscaleTierBPortrait ?? this.upscaleTierBPortrait,
      cropCenterX: cropCenterX ?? this.cropCenterX,
      cropCenterY: cropCenterY ?? this.cropCenterY,
      cropZoom: cropZoom ?? this.cropZoom,
      landscapeCropCenterX: landscapeCropCenterX ?? this.landscapeCropCenterX,
      landscapeCropCenterY: landscapeCropCenterY ?? this.landscapeCropCenterY,
      landscapeCropZoom: landscapeCropZoom ?? this.landscapeCropZoom,
      customAspectRatio: customAspectRatio ?? this.customAspectRatio,
      thermalLevel: thermalLevel ?? this.thermalLevel,
      thermalWarningMessage: clearThermalWarning
          ? null
          : (thermalWarningMessage ?? this.thermalWarningMessage),
      tierCExportProgress: clearTierCProgress
          ? null
          : (tierCExportProgress ?? this.tierCExportProgress),
      countdownSeconds: countdownSeconds ?? this.countdownSeconds,
      countdownRemaining: clearCountdown
          ? null
          : (countdownRemaining ?? this.countdownRemaining),
      remoteShutterEnabled: remoteShutterEnabled ?? this.remoteShutterEnabled,
      safeAreaGuide: safeAreaGuide ?? this.safeAreaGuide,
      recoveredSessionCount:
          recoveredSessionCount ?? this.recoveredSessionCount,
      colorGrade: colorGrade ?? this.colorGrade,
      manualControls: manualControls ?? this.manualControls,
      gridType: gridType ?? this.gridType,
      showLevelIndicator: showLevelIndicator ?? this.showLevelIndicator,
      histogramBins: histogramBins ?? this.histogramBins,
      levelDegrees: levelDegrees ?? this.levelDegrees,
      lastFocusTap:
          clearFocusTap ? null : (lastFocusTap ?? this.lastFocusTap),
      recordingState: recordingState ?? this.recordingState,
      activeSessionId:
          clearSessionId ? null : (activeSessionId ?? this.activeSessionId),
      recordingElapsed: recordingElapsed ?? this.recordingElapsed,
      audioLevelDb: audioLevelDb ?? this.audioLevelDb,
      lastRecordingResult: lastRecordingResult ?? this.lastRecordingResult,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastEvent: lastEvent ?? this.lastEvent,
    );
  }
}

class CameraEngineNotifier extends Notifier<CameraEngineState> {
  StreamSubscription<CameraEvent>? _eventSub;
  Timer? _recordingTicker;
  Timer? _focusReticleTimer;
  Timer? _countdownTimer;
  Duration _accumulatedBeforePause = Duration.zero;
  DateTime? _segmentStartedAt;

  @override
  CameraEngineState build() {
    final bridge = ref.watch(cameraBridgeProvider);
    _eventSub?.cancel();
    _eventSub = bridge.events.listen(_handleNativeEvent);
    ref.onDispose(() {
      _eventSub?.cancel();
      _recordingTicker?.cancel();
      _focusReticleTimer?.cancel();
      _countdownTimer?.cancel();
    });
    return CameraEngineState();
  }

  void _handleNativeEvent(CameraEvent event) {
    switch (event.type) {
      case CameraEventType.recordingStarting:
        state = state.copyWith(
          lastEvent: event,
          recordingState: RecordingLifecycleState.starting,
          recordingElapsed: Duration.zero,
        );
      case CameraEventType.recordingStarted:
        _accumulatedBeforePause = Duration.zero;
        _startElapsedTicker();
        if (ref.read(teleprompterProvider).enabled) {
          ref
              .read(teleprompterProvider.notifier)
              .update((s) => s.copyWith(isScrolling: true));
        }
        state = state.copyWith(
          lastEvent: event,
          recordingState: RecordingLifecycleState.recording,
          recordingElapsed: Duration.zero,
        );
      case CameraEventType.recordingPaused:
        _recordingTicker?.cancel();
        if (_segmentStartedAt != null) {
          _accumulatedBeforePause +=
              DateTime.now().difference(_segmentStartedAt!);
          _segmentStartedAt = null;
        }
        if (ref.read(teleprompterProvider).enabled) {
          ref
              .read(teleprompterProvider.notifier)
              .update((s) => s.copyWith(isScrolling: false));
        }
        state = state.copyWith(
          lastEvent: event,
          recordingState: RecordingLifecycleState.paused,
        );
      case CameraEventType.recordingResumed:
        _startElapsedTicker();
        if (ref.read(teleprompterProvider).enabled) {
          ref
              .read(teleprompterProvider.notifier)
              .update((s) => s.copyWith(isScrolling: true));
        }
        state = state.copyWith(
          lastEvent: event,
          recordingState: RecordingLifecycleState.recording,
        );
      case CameraEventType.audioLevel:
        state = state.copyWith(audioLevelDb: event.audioLevelDb ?? -60.0);
      case CameraEventType.histogramData:
        if (state.manualControls.histogramEnabled &&
            event.histogramBins != null) {
          state = state.copyWith(histogramBins: event.histogramBins);
        }
      case CameraEventType.levelAngle:
        if (state.showLevelIndicator && event.levelDegrees != null) {
          state = state.copyWith(levelDegrees: event.levelDegrees);
        }
      case CameraEventType.thermalChanged:
        final level = event.thermalLevel ?? ThermalLevel.nominal;
        final warning = switch (level) {
          ThermalLevel.serious =>
            'Phone is getting warm. Switch to a lighter quality mode.',
          ThermalLevel.critical =>
            'Phone overheated: recording stopped safely and saved your files.',
          ThermalLevel.nominal || ThermalLevel.moderate => null,
        };
        state = state.copyWith(
          lastEvent: event,
          thermalLevel: level,
          thermalWarningMessage: warning,
          clearThermalWarning: warning == null,
        );
      case CameraEventType.batteryWarning:
        state = state.copyWith(
          lastEvent: event,
          batteryPercent: event.batteryPercent ?? state.batteryPercent,
        );
      case CameraEventType.hardwareShutterPressed:
        if (state.remoteShutterEnabled && state.preview != null) {
          final mode = ref.read(cameraSkeletonUiProvider).mode;
          if (state.isRecordingActive) {
            unawaited(stopRecording(mode: mode));
          } else {
            unawaited(startRecordingWithCountdown(mode));
          }
        }
      case CameraEventType.postExportProgress:
        state = state.copyWith(
          tierCExportProgress: event.exportProgress ?? 0.0,
        );
      case CameraEventType.postExportCompleted:
      case CameraEventType.postExportFailed:
        state = state.copyWith(
          lastEvent: event,
          clearTierCProgress: true,
          errorMessage: event.type == CameraEventType.postExportFailed
              ? UserFacingMessages.friendlyError(event.message)
              : null,
        );
      case CameraEventType.storageWarning:
        state = state.copyWith(
          lastEvent: event,
          storageStatus: event.storageStatus ?? state.storageStatus,
          errorMessage: UserFacingMessages.friendlyError(event.message),
        );
      case CameraEventType.recordingStopped:
        _recordingTicker?.cancel();
        _recordingTicker = null;
        _segmentStartedAt = null;
        _accumulatedBeforePause = Duration.zero;
        if (ref.read(teleprompterProvider).enabled) {
          ref
              .read(teleprompterProvider.notifier)
              .update((s) => s.copyWith(isScrolling: false));
        }
        final result = event.recordingResult;
        if (result != null) {
          _persistFinalizedResult(result);
        }
        state = state.copyWith(
          lastEvent: event,
          recordingState: RecordingLifecycleState.idle,
          clearSessionId: true,
          recordingElapsed: Duration.zero,
          audioLevelDb: -60.0,
          lastRecordingResult: result,
        );
      case CameraEventType.recordingError:
      case CameraEventType.cameraError:
        _recordingTicker?.cancel();
        _recordingTicker = null;
        state = state.copyWith(
          lastEvent: event,
          recordingState: RecordingLifecycleState.idle,
          errorMessage: UserFacingMessages.friendlyError(event.message),
        );
      case CameraEventType.previewStarted:
      case CameraEventType.previewStopped:
      case CameraEventType.permissionChanged:
        state = state.copyWith(lastEvent: event);
    }
  }

  void _startElapsedTicker() {
    _segmentStartedAt = DateTime.now();
    _recordingTicker?.cancel();
    _recordingTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final started = _segmentStartedAt;
      if (started != null &&
          state.recordingState == RecordingLifecycleState.recording) {
        state = state.copyWith(
          recordingElapsed:
              _accumulatedBeforePause + DateTime.now().difference(started),
        );
      }
    });
  }

  Future<void> _persistFinalizedResult(RecordingSessionResult result) async {
    try {
      await ref.read(sessionRepositoryProvider).markSessionFinalized(
            sessionId: result.sessionId,
            outputs: result.outputs
                .map(
                  (o) => RecordedOutputItem(
                    role: o.role,
                    filePath: o.filePath,
                    galleryUri: o.galleryUri,
                    width: o.width,
                    height: o.height,
                    durationMs: o.durationMs,
                    fileSizeBytes: o.fileSizeBytes,
                    codec: o.codec.name,
                  ),
                )
                .toList(),
            cropPathJson: result.cropPathJson,
          );
    } catch (_) {}
  }

  Future<int> scanForCrashRecovery() async {
    final sessionRepo = ref.read(sessionRepositoryProvider);
    final bridge = ref.read(cameraBridgeProvider);
    final interrupted = await sessionRepo.findInterruptedSessions();
    var recovered = 0;

    for (final session in interrupted) {
      final settings = _safeJsonMap(session.settingsSnapshotJson);
      final codecName = settings['codec'] as String? ?? 'h264';
      // Check standard recording file paths in app-private storage? We inspect any
      // recorded output paths or check if outputs were partially persisted.
      final existingOutputs = SessionRepository.parseOutputs(session.outputsJson);
      final validOutputs = <RecordedOutputItem>[];
      for (final out in existingOutputs) {
        try {
          final inspection = await bridge.inspectVideoFile(out.filePath);
          if (inspection.isPlayable) {
            validOutputs.add(
              RecordedOutputItem(
                role: out.role,
                filePath: out.filePath,
                galleryUri: out.galleryUri,
                width: inspection.width,
                height: inspection.height,
                durationMs: inspection.durationMs,
                fileSizeBytes: inspection.fileSizeBytes,
                codec: codecName,
              ),
            );
          }
        } catch (_) {}
      }

      if (validOutputs.isNotEmpty) {
        await sessionRepo.markSessionRecovered(
          sessionId: session.id,
          outputs: validOutputs,
        );
        recovered++;
      } else {
        await sessionRepo.markSessionFailed(session.id);
      }
    }

    state = state.copyWith(recoveredSessionCount: recovered);
    return recovered;
  }

  Map<String, dynamic> _safeJsonMap(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  Future<void> initialize({bool startPreviewIfGranted = true}) async {
    if (state.isInitializing) return;
    state = state.copyWith(isInitializing: true, clearError: true);

    final bridge = ref.read(cameraBridgeProvider);
    try {
      await scanForCrashRecovery();
      final perms = await bridge.checkPermissions();
      var caps = await bridge.probeCapabilities();
      DryRunResult? cachedDryRun;

      try {
        final cacheRepo = ref.read(capabilityCacheRepoProvider);
        final cached = await cacheRepo.loadForDevice(
          deviceModel: caps.deviceModel,
          osVersion: caps.osVersion,
          appVersion: caps.appVersion,
        );
        if (cached != null && cached.dryRunPassed) {
          final parsedTier = DualRecordingTier.values.firstWhere(
            (t) => t.name == cached.verifiedDualTier,
            orElse: () => caps.probedDualTier,
          );
          final map = _safeJsonMap(cached.payloadJson);
          cachedDryRun = DryRunResult(
            verifiedTier: parsedTier,
            tier60FpsSupported: map['tier60FpsSupported'] as bool? ?? false,
            reason:
                map['dualTierReason'] as String? ?? 'Loaded verified dry-run cache.',
            notes: ((map['notes'] as List<dynamic>?) ?? const [])
                .map((e) => e.toString())
                .toList(),
          );
          caps = DeviceCapabilities(
            platform: caps.platform,
            deviceModel: caps.deviceModel,
            osVersion: caps.osVersion,
            appVersion: caps.appVersion,
            lenses: caps.lenses,
            videoEncoders: caps.videoEncoders,
            audioInputs: caps.audioInputs,
            supportsConcurrentCameras: caps.supportsConcurrentCameras,
            supportsPauseResume: caps.supportsPauseResume,
            probedDualTier: parsedTier,
            dualTierVerifiedByDryRun: true,
            dualTierReason: cachedDryRun.reason,
            probeNotes: caps.probeNotes,
            probedAtEpochMs: caps.probedAtEpochMs,
          );
        } else {
          await cacheRepo.saveProbe(caps);
        }
      } catch (_) {}

      PreviewSessionInfo? preview = state.preview;
      if (startPreviewIfGranted &&
          perms.camera == PermissionState.granted &&
          preview == null) {
        preview = await bridge.startPreview(
          cameraId: caps.lenses.isNotEmpty ? caps.lenses.first.id : null,
        );
      }

      ColorGradeState activeGrade = state.colorGrade;
      if (activeGrade.isIdentity) {
        final restored =
            await ref.read(lutStorageProvider).loadActiveColorGrade();
        if (restored != null) {
          activeGrade = restored;
        }
      }

      final clamped = _clampForLens(caps, preview?.cameraId);
      if (preview != null) {
        try {
          await bridge.setTargetFps(clamped.fps);
          await bridge.applyColorLook(activeGrade.toPigeon());
        } catch (_) {}
      }

      final totalBitrate = (state.customVideoBitrateBps ??
              BitrateEstimator.recommendedVideoBitrateBps(
                width: clamped.resolution.width,
                height: clamped.resolution.height,
                fps: clamped.fps,
                codec: clamped.codec,
              )) +
          BitrateEstimator.defaultAudioBitrateBps;

      StorageStatus? storage;
      int? battery;
      try {
        storage = await bridge.getStorageStatus(totalBitrate);
        battery = await bridge.getBatteryPercent();
      } catch (_) {}

      state = state.copyWith(
        isInitializing: false,
        permissions: perms,
        capabilities: caps,
        dryRunResult: cachedDryRun,
        preview: preview,
        colorGrade: activeGrade,
        selectedResolution: clamped.resolution,
        selectedFps: clamped.fps,
        selectedCodec: clamped.codec,
        formatNotice: clamped.changeReason,
        clearFormatNotice: clamped.changeReason == null,
        storageStatus: storage,
        batteryPercent: battery,
      );
    } catch (e) {
      state = state.copyWith(
        isInitializing: false,
        errorMessage: UserFacingMessages.friendlyError(e.toString()),
      );
    }
  }

  Future<void> applyColorGrade(ColorGradeState next) async {
    if (state.isRecordingActive) {
      state = state.copyWith(
        errorMessage: 'Stop recording before changing the color look or preset.',
      );
      return;
    }
    state = state.copyWith(colorGrade: next);
    unawaited(ref.read(lutStorageProvider).saveActiveColorGrade(next));
    if (state.preview != null) {
      try {
        await ref.read(cameraBridgeProvider).applyColorLook(next.toPigeon());
      } catch (e) {
        state = state.copyWith(
          errorMessage: UserFacingMessages.friendlyError(e.toString()),
        );
      }
    }
  }

  void setCountdownSeconds(int seconds) {
    state = state.copyWith(countdownSeconds: seconds);
  }

  void setRemoteShutterEnabled(bool enabled) {
    state = state.copyWith(remoteShutterEnabled: enabled);
  }

  void setSafeAreaGuide(SafeAreaGuideType guide) {
    state = state.copyWith(safeAreaGuide: guide);
  }

  Future<void> saveCurrentAsRecordingPreset(String name) async {
    final ui = ref.read(cameraSkeletonUiProvider);
    await ref.read(presetRepositoryProvider).saveRecordingPreset(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      config: {
        'mode': ui.mode.name,
        'resolution': state.selectedResolution.name,
        'fps': state.selectedFps,
        'codec': state.selectedCodec.name,
        'customBitrate': state.customVideoBitrateBps,
        'grid': state.gridType.name,
        'safeArea': state.safeAreaGuide.name,
        'countdownSeconds': state.countdownSeconds,
        'colorGrade': state.colorGrade.toJson(),
      },
    );
  }

  Future<void> applyRecordingPreset(RecordingPreset preset) async {
    final map = _safeJsonMap(preset.configJson);
    final modeName = map['mode'] as String?;
    if (modeName != null) {
      final mode = CaptureMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => CaptureMode.dual,
      );
      ref.read(cameraSkeletonUiProvider.notifier).setMode(mode);
    }
    final resName = map['resolution'] as String?;
    if (resName != null) {
      final res = VideoResolutionOption.values.firstWhere(
        (r) => r.name == resName,
        orElse: () => state.selectedResolution,
      );
      await setResolution(res);
    }
    final fps = (map['fps'] as num?)?.toInt();
    if (fps != null) await setFps(fps);
    final codecName = map['codec'] as String?;
    if (codecName != null) {
      final codec = VideoCodecType.values.firstWhere(
        (c) => c.name == codecName,
        orElse: () => state.selectedCodec,
      );
      await setCodec(codec);
    }
    final gridName = map['grid'] as String?;
    if (gridName != null) {
      setGridType(
        CompositionGridType.values.firstWhere(
          (g) => g.name == gridName,
          orElse: () => CompositionGridType.off,
        ),
      );
    }
    final safeName = map['safeArea'] as String?;
    if (safeName != null) {
      setSafeAreaGuide(
        SafeAreaGuideType.values.firstWhere(
          (s) => s.name == safeName,
          orElse: () => SafeAreaGuideType.off,
        ),
      );
    }
    final cd = (map['countdownSeconds'] as num?)?.toInt();
    if (cd != null) setCountdownSeconds(cd);

    final gradeMap = map['colorGrade'];
    if (gradeMap is Map<String, dynamic>) {
      await applyColorGrade(ColorGradeState.fromJson(gradeMap));
    }
  }

  Future<DryRunResult?> runDualDryRun() async {
    if (state.isRunningDryRun || state.isRecordingActive) return null;
    final caps = state.capabilities;
    final lens = state.activeLens;
    if (caps == null || lens == null) return null;

    state = state.copyWith(isRunningDryRun: true, clearError: true);
    try {
      final result = await ref
          .read(cameraBridgeProvider)
          .runDualDryRun(lens.id, state.selectedCodec);

      final updatedCaps = DeviceCapabilities(
        platform: caps.platform,
        deviceModel: caps.deviceModel,
        osVersion: caps.osVersion,
        appVersion: caps.appVersion,
        lenses: caps.lenses,
        videoEncoders: caps.videoEncoders,
        audioInputs: caps.audioInputs,
        supportsConcurrentCameras: caps.supportsConcurrentCameras,
        supportsPauseResume: caps.supportsPauseResume,
        probedDualTier: result.verifiedTier,
        dualTierVerifiedByDryRun: true,
        dualTierReason: result.reason,
        probeNotes: caps.probeNotes,
        probedAtEpochMs: DateTime.now().millisecondsSinceEpoch,
      );

      try {
        await ref.read(capabilityCacheRepoProvider).saveDryRunVerification(
              capabilities: updatedCaps,
              dryRun: result,
            );
      } catch (_) {}

      state = state.copyWith(
        isRunningDryRun: false,
        capabilities: updatedCaps,
        dryRunResult: result,
        clearDualOverride: true,
      );
      return result;
    } catch (e) {
      state = state.copyWith(
        isRunningDryRun: false,
        errorMessage: UserFacingMessages.friendlyError(e.toString()),
      );
      return null;
    }
  }

  void setDualTierOverride(DualRecordingTier tier) {
    if (!DualTierResolver.isTierAllowed(
      maxVerifiedTier: state.maxVerifiedDualTier,
      requestedTier: tier,
    )) {
      return;
    }
    state = state.copyWith(selectedDualTierOverride: tier);
  }

  void dropDualTierForThermal() {
    final next = switch (state.activeDualTier) {
      DualRecordingTier.tierA => DualRecordingTier.tierB,
      DualRecordingTier.tierB => DualRecordingTier.tierC,
      DualRecordingTier.tierC ||
      DualRecordingTier.tierD ||
      DualRecordingTier.unverified => DualRecordingTier.tierD,
    };
    state = state.copyWith(
      selectedDualTierOverride: next,
      clearThermalWarning: true,
    );
  }

  void setUpscaleTierBPortrait(bool enabled) {
    if (state.isRecordingActive) return;
    state = state.copyWith(upscaleTierBPortrait: enabled);
  }

  void setCustomAspectRatio(double aspect) {
    state = state.copyWith(customAspectRatio: aspect.clamp(0.5, 2.0));
  }

  Future<void> updateLiveCrop({
    double? centerX,
    double? centerY,
    double? zoom,
    required CaptureMode mode,
    bool isLandscapeTarget = false,
  }) async {
    if (isLandscapeTarget) {
      final nx = (centerX ?? state.landscapeCropCenterX).clamp(0.0, 1.0);
      final ny = (centerY ?? state.landscapeCropCenterY).clamp(0.0, 1.0);
      final nz = (zoom ?? state.landscapeCropZoom).clamp(1.0, 3.0);
      state = state.copyWith(
        landscapeCropCenterX: nx,
        landscapeCropCenterY: ny,
        landscapeCropZoom: nz,
      );

      if (state.preview != null) {
        try {
          await ref.read(cameraBridgeProvider).updateLiveCrop(
                CropWindowConfig(
                  centerX: nx,
                  centerY: ny,
                  zoom: nz,
                  targetAspectRatio: 16.0 / 9.0,
                  isLandscapeTarget: true,
                ),
              );
        } catch (_) {}
      }
      return;
    }

    final nx = (centerX ?? state.cropCenterX).clamp(0.0, 1.0);
    final ny = (centerY ?? state.cropCenterY).clamp(0.0, 1.0);
    final nz = (zoom ?? state.cropZoom).clamp(1.0, 3.0);
    state = state.copyWith(cropCenterX: nx, cropCenterY: ny, cropZoom: nz);

    if (state.preview != null) {
      try {
        await ref.read(cameraBridgeProvider).updateLiveCrop(
              CropWindowConfig(
                centerX: nx,
                centerY: ny,
                zoom: nz,
                targetAspectRatio: state.targetAspectForMode(mode),
                isLandscapeTarget: false,
              ),
            );
      } catch (_) {}
    }
  }

  Future<void> resetCrop({
    required CaptureMode mode,
    required bool isLandscapeTarget,
  }) {
    return updateLiveCrop(
      centerX: 0.5,
      centerY: 0.5,
      zoom: 1.0,
      mode: mode,
      isLandscapeTarget: isLandscapeTarget,
    );
  }

  Future<void> selectZoomPreset(double targetZoom) async {
    final caps = state.capabilities;
    final active = state.activeLens;
    if (caps != null && active != null && targetZoom < 0.9) {
      final ultraWide = caps.lenses.cast<CameraLensInfo?>().firstWhere(
            (l) =>
                l?.facing == active.facing &&
                l?.lensType == LensType.ultraWide,
            orElse: () => null,
          );
      if (ultraWide != null && ultraWide.id != active.id) {
        await selectCamera(ultraWide.id);
        return;
      }
    }
    await updateManualControls(
      (c) => ManualControlsConfig(
        zoomRatio: targetZoom,
        autoFocus: c.autoFocus,
        focusDistanceNormalized: c.focusDistanceNormalized,
        afLock: c.afLock,
        aeLock: c.aeLock,
        evCompensation: c.evCompensation,
        autoExposure: c.autoExposure,
        iso: c.iso,
        shutterNs: c.shutterNs,
        wbPreset: c.wbPreset,
        wbKelvin: c.wbKelvin,
        stabilization: c.stabilization,
        torchEnabled: c.torchEnabled,
        mirrorFrontPreview: c.mirrorFrontPreview,
        focusPeakingEnabled: c.focusPeakingEnabled,
        zebrasEnabled: c.zebrasEnabled,
        zebraThreshold: c.zebraThreshold,
        histogramEnabled: c.histogramEnabled,
      ),
    );
  }

  Future<void> refreshProbeOnly() async {
    state = state.copyWith(isInitializing: true, clearError: true);
    try {
      final caps = await ref.read(cameraBridgeProvider).probeCapabilities();
      try {
        await ref.read(capabilityCacheRepoProvider).saveProbe(caps);
      } catch (_) {}
      final clamped = _clampForLens(caps, state.preview?.cameraId);
      state = state.copyWith(
        isInitializing: false,
        capabilities: caps,
        selectedResolution: clamped.resolution,
        selectedFps: clamped.fps,
        selectedCodec: clamped.codec,
        formatNotice: clamped.changeReason,
        clearFormatNotice: clamped.changeReason == null,
      );
    } catch (e) {
      state = state.copyWith(
        isInitializing: false,
        errorMessage: UserFacingMessages.friendlyError(e.toString()),
      );
    }
  }

  Future<void> updateManualControls(
    ManualControlsConfig Function(ManualControlsConfig current) transform,
  ) async {
    final lens = state.activeLens;
    var next = transform(state.manualControls);
    if (lens != null) {
      final clampedZoom =
          next.zoomRatio.clamp(lens.zoomRange.min, lens.zoomRange.max);
      final evMin = lens.evRange?.min ?? -2.0;
      final evMax = lens.evRange?.max ?? 2.0;
      final clampedEv = next.evCompensation.clamp(evMin, evMax);
      final isoMin = lens.isoRange?.min ?? 50;
      final isoMax = lens.isoRange?.max ?? 3200;
      final clampedIso = next.iso.clamp(isoMin, isoMax);
      final expMin = lens.exposureTimeNsRange?.min ?? 250000;
      final expMax = lens.exposureTimeNsRange?.max ?? 100000000;
      final clampedShutter = next.shutterNs.clamp(expMin, expMax);

      next = ManualControlsConfig(
        zoomRatio: clampedZoom,
        autoFocus: lens.supportsManualFocus ? next.autoFocus : true,
        focusDistanceNormalized: next.focusDistanceNormalized.clamp(0.0, 1.0),
        afLock: next.afLock,
        aeLock: next.aeLock,
        evCompensation: clampedEv,
        autoExposure: lens.supportsManualExposure ? next.autoExposure : true,
        iso: clampedIso,
        shutterNs: clampedShutter,
        wbPreset: next.wbPreset,
        wbKelvin: next.wbKelvin.clamp(2500, 8000),
        stabilization: _clampStabilization(next.stabilization, lens),
        torchEnabled: lens.hasFlash ? next.torchEnabled : false,
        mirrorFrontPreview: next.mirrorFrontPreview,
        focusPeakingEnabled: next.focusPeakingEnabled,
        zebrasEnabled: next.zebrasEnabled,
        zebraThreshold: next.zebraThreshold.clamp(0.7, 1.0),
        histogramEnabled: next.histogramEnabled,
      );
    }

    state = state.copyWith(
      manualControls: next,
      histogramBins: next.histogramEnabled ? state.histogramBins : const [],
    );

    if (state.preview != null) {
      try {
        await ref.read(cameraBridgeProvider).applyManualControls(next);
      } catch (_) {}
    }
  }

  StabilizationMode _clampStabilization(
    StabilizationMode desired,
    CameraLensInfo lens,
  ) {
    if (desired == StabilizationMode.ois && !lens.supportsOis) {
      return lens.supportsEis ? StabilizationMode.eis : StabilizationMode.off;
    }
    if (desired == StabilizationMode.eis && !lens.supportsEis) {
      return StabilizationMode.off;
    }
    return desired;
  }

  Future<void> tapToFocus(Offset normalizedPoint) async {
    final clamped = Offset(
      normalizedPoint.dx.clamp(0.0, 1.0),
      normalizedPoint.dy.clamp(0.0, 1.0),
    );
    state = state.copyWith(lastFocusTap: clamped);
    _focusReticleTimer?.cancel();
    _focusReticleTimer = Timer(const Duration(milliseconds: 1200), () {
      state = state.copyWith(clearFocusTap: true);
    });

    if (state.preview != null) {
      try {
        await ref
            .read(cameraBridgeProvider)
            .triggerTapToFocus(clamped.dx, clamped.dy);
      } catch (_) {}
    }
  }

  void setGridType(CompositionGridType type) {
    state = state.copyWith(gridType: type);
  }

  void toggleLevelIndicator() {
    state = state.copyWith(showLevelIndicator: !state.showLevelIndicator);
  }

  Future<void> setResolution(VideoResolutionOption res) async {
    if (state.isRecordingActive) return;
    final caps = state.capabilities;
    final lens = state.activeLens;
    if (caps == null || lens == null) return;

    final clamped = VideoFormatResolver.clampSelection(
      lens: lens,
      encoders: caps.videoEncoders,
      desiredResolution: res,
      desiredFps: state.selectedFps,
      desiredCodec: state.selectedCodec,
    );

    await _applyFormatSelection(
      resolution: clamped.resolution,
      fps: clamped.fps,
      codec: clamped.codec,
      notice: clamped.changeReason,
    );
  }

  Future<void> setFps(int fps) async {
    if (state.isRecordingActive) return;
    final caps = state.capabilities;
    final lens = state.activeLens;
    if (caps == null || lens == null) return;

    final clamped = VideoFormatResolver.clampSelection(
      lens: lens,
      encoders: caps.videoEncoders,
      desiredResolution: state.selectedResolution,
      desiredFps: fps,
      desiredCodec: state.selectedCodec,
    );

    String? notice = clamped.changeReason;
    if (clamped.fps > 60) {
      final ui = ref.read(cameraSkeletonUiProvider);
      if (ui.mode == CaptureMode.dual) {
        ref.read(cameraSkeletonUiProvider.notifier).setMode(CaptureMode.landscape);
      }
      notice = notice ??
          'Slow motion (${clamped.fps} FPS) records one video format at a time.';
    }

    await _applyFormatSelection(
      resolution: clamped.resolution,
      fps: clamped.fps,
      codec: clamped.codec,
      notice: notice,
    );
  }

  Future<void> setCodec(VideoCodecType codec) async {
    if (state.isRecordingActive) return;
    final caps = state.capabilities;
    final lens = state.activeLens;
    if (caps == null || lens == null) return;

    final clamped = VideoFormatResolver.clampSelection(
      lens: lens,
      encoders: caps.videoEncoders,
      desiredResolution: state.selectedResolution,
      desiredFps: state.selectedFps,
      desiredCodec: codec,
    );

    await _applyFormatSelection(
      resolution: clamped.resolution,
      fps: clamped.fps,
      codec: clamped.codec,
      notice: clamped.changeReason,
    );
  }

  Future<void> setCustomBitrateBps(int? bitrateBps) async {
    if (state.isRecordingActive) return;
    state = state.copyWith(
      customVideoBitrateBps: bitrateBps,
      clearCustomBitrate: bitrateBps == null,
    );
    await _refreshStorageEstimate();
  }

  Future<void> _applyFormatSelection({
    required VideoResolutionOption resolution,
    required int fps,
    required VideoCodecType codec,
    String? notice,
  }) async {
    if (state.preview != null) {
      try {
        await ref.read(cameraBridgeProvider).setTargetFps(fps);
      } catch (_) {}
    }
    state = state.copyWith(
      selectedResolution: resolution,
      selectedFps: fps,
      selectedCodec: codec,
      formatNotice: notice,
      clearFormatNotice: notice == null,
    );
    await _refreshStorageEstimate();
  }

  Future<void> _refreshStorageEstimate() async {
    try {
      final storage = await ref
          .read(cameraBridgeProvider)
          .getStorageStatus(state.effectiveTotalBitrateBps);
      state = state.copyWith(storageStatus: storage);
    } catch (_) {}
  }

  ClampedFormatSelection _clampForLens(
    DeviceCapabilities caps,
    String? cameraId,
  ) {
    if (caps.lenses.isEmpty) {
      return ClampedFormatSelection(
        resolution: state.selectedResolution,
        fps: state.selectedFps,
        codec: state.selectedCodec,
      );
    }
    final lens = caps.lenses.cast<CameraLensInfo?>().firstWhere(
          (l) => l?.id == cameraId,
          orElse: () => caps.lenses.first,
        )!;
    return VideoFormatResolver.clampSelection(
      lens: lens,
      encoders: caps.videoEncoders,
      desiredResolution: state.selectedResolution,
      desiredFps: state.selectedFps,
      desiredCodec: state.selectedCodec,
    );
  }

  Future<void> flipCamera() async {
    if (state.isRecordingActive) {
      state = state.copyWith(
        errorMessage: 'Stop recording before switching cameras.',
      );
      return;
    }
    final caps = state.capabilities;
    final current = state.preview;
    if (caps == null || caps.lenses.length < 2) {
      state = state.copyWith(
        errorMessage: 'Only one camera lens detected on this device.',
      );
      return;
    }

    final currentFacing =
        current?.isFrontFacing == true ? LensFacing.front : LensFacing.back;
    final targetFacing =
        currentFacing == LensFacing.back ? LensFacing.front : LensFacing.back;

    final targetLens = caps.lenses.cast<CameraLensInfo?>().firstWhere(
          (l) => l?.facing == targetFacing,
          orElse: () => caps.lenses.cast<CameraLensInfo?>().firstWhere(
                (l) => l?.id != current?.cameraId,
                orElse: () => null,
              ),
        );

    if (targetLens == null) {
      state = state.copyWith(
        errorMessage: 'No alternate camera lens available.',
      );
      return;
    }

    await selectCamera(targetLens.id);
  }

  Future<void> selectCamera(String cameraId) async {
    state = state.copyWith(isInitializing: true, clearError: true);
    try {
      final bridge = ref.read(cameraBridgeProvider);
      final preview = await bridge.switchCamera(cameraId);
      final caps = state.capabilities;
      if (caps != null) {
        final clamped = _clampForLens(caps, preview.cameraId);
        try {
          await bridge.setTargetFps(clamped.fps);
          await bridge.applyColorLook(state.colorGrade.toPigeon());
        } catch (_) {}
        state = state.copyWith(
          isInitializing: false,
          preview: preview,
          selectedResolution: clamped.resolution,
          selectedFps: clamped.fps,
          selectedCodec: clamped.codec,
          cropCenterX: 0.5,
          cropCenterY: 0.5,
          cropZoom: 1.0,
          landscapeCropCenterX: 0.5,
          landscapeCropCenterY: 0.5,
          landscapeCropZoom: 1.0,
          formatNotice: clamped.changeReason,
          clearFormatNotice: clamped.changeReason == null,
        );
        await updateManualControls((c) {
          return ManualControlsConfig(
            zoomRatio: 1.0,
            autoFocus: c.autoFocus,
            focusDistanceNormalized: c.focusDistanceNormalized,
            afLock: false,
            aeLock: false,
            evCompensation: c.evCompensation,
            autoExposure: c.autoExposure,
            iso: c.iso,
            shutterNs: c.shutterNs,
            wbPreset: c.wbPreset,
            wbKelvin: c.wbKelvin,
            stabilization: c.stabilization,
            torchEnabled: false,
            mirrorFrontPreview: c.mirrorFrontPreview,
            focusPeakingEnabled: c.focusPeakingEnabled,
            zebrasEnabled: c.zebrasEnabled,
            zebraThreshold: c.zebraThreshold,
            histogramEnabled: c.histogramEnabled,
          );
        });
        await _refreshStorageEstimate();
      } else {
        state = state.copyWith(isInitializing: false, preview: preview);
      }
    } catch (e) {
      state = state.copyWith(
        isInitializing: false,
        errorMessage: UserFacingMessages.friendlyError(e.toString()),
      );
    }
  }

  Future<void> startRecordingWithCountdown(CaptureMode mode) async {
    if (state.isRecordingActive) return;
    if (state.countdownRemaining != null) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
      state = state.copyWith(clearCountdown: true);
      return;
    }
    if (state.countdownSeconds <= 0) {
      await startRecordingForMode(mode);
      return;
    }

    state = state.copyWith(countdownRemaining: state.countdownSeconds);
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final rem = state.countdownRemaining;
      if (rem == null || rem <= 1) {
        timer.cancel();
        _countdownTimer = null;
        state = state.copyWith(clearCountdown: true);
        unawaited(startRecordingForMode(mode));
      } else {
        state = state.copyWith(countdownRemaining: rem - 1);
      }
    });
  }

  Future<void> pauseOrResumeRecording() async {
    if (state.capabilities?.supportsPauseResume != true) return;
    final bridge = ref.read(cameraBridgeProvider);
    if (state.recordingState == RecordingLifecycleState.recording) {
      await bridge.pauseRecording();
    } else if (state.recordingState == RecordingLifecycleState.paused) {
      await bridge.resumeRecording();
    }
  }

  Future<void> startRecordingForMode(CaptureMode mode) async {
    if (state.isRecordingActive) return;
    final preview = state.preview;
    final caps = state.capabilities;
    if (preview == null || caps == null) {
      state = state.copyWith(
        errorMessage: 'Camera preview must be active before recording.',
      );
      return;
    }

    final bridge = ref.read(cameraBridgeProvider);
    final perms = await bridge.checkPermissions();
    if (perms.camera != PermissionState.granted) {
      state = state.copyWith(
        permissions: perms,
        errorMessage: 'Camera permission is required to record.',
      );
      return;
    }

    final plan = DualTierResolver.resolvePlan(
      effectiveTier: state.activeDualTier,
      outputMode: mode.outputMode,
      selectedWidth: state.selectedResolution.width,
      selectedHeight: state.selectedResolution.height,
      upscaleTierBPortrait: state.upscaleTierBPortrait,
      customAspectRatio: state.customAspectRatio,
    );

    if (mode == CaptureMode.dual &&
        plan.activeTier == DualRecordingTier.tierD) {
      state = state.copyWith(errorMessage: plan.tierExplanation);
      return;
    }

    final enableAudio = perms.microphone == PermissionState.granted;
    final sessionId = DateTime.now().millisecondsSinceEpoch.toString();
    final primaryBitrate = state.customVideoBitrateBps ??
        BitrateEstimator.recommendedVideoBitrateBps(
          width: plan.primaryWidth,
          height: plan.primaryHeight,
          fps: state.selectedFps,
          codec: state.selectedCodec,
        );
    final secondaryBitrate =
        (mode == CaptureMode.dual && !plan.requiresPostExport)
            ? state.effectiveSecondaryBitrateBps(plan)
            : 0;

    final config = RecordingConfig(
      sessionId: sessionId,
      cameraId: preview.cameraId,
      outputMode: plan.outputMode,
      dualTier: plan.activeTier,
      width: plan.primaryWidth,
      height: plan.primaryHeight,
      secondaryWidth: plan.requiresPostExport ? 0 : plan.secondaryWidth,
      secondaryHeight: plan.requiresPostExport ? 0 : plan.secondaryHeight,
      fps: state.selectedFps,
      codec: state.selectedCodec,
      videoBitrateBps: primaryBitrate,
      secondaryVideoBitrateBps: secondaryBitrate,
      audioSampleRate: 48000,
      audioBitrateBps: BitrateEstimator.defaultAudioBitrateBps,
      enableAudio: enableAudio,
      saveToGallery: true,
      initialCrop: CropWindowConfig(
        centerX: state.cropCenterX,
        centerY: state.cropCenterY,
        zoom: state.cropZoom,
        targetAspectRatio: state.targetAspectForMode(mode),
        isLandscapeTarget: false,
      ),
      landscapeInitialCrop: CropWindowConfig(
        centerX: state.landscapeCropCenterX,
        centerY: state.landscapeCropCenterY,
        zoom: state.landscapeCropZoom,
        targetAspectRatio: 16.0 / 9.0,
        isLandscapeTarget: true,
      ),
    );

    state = state.copyWith(
      recordingState: RecordingLifecycleState.starting,
      activeSessionId: sessionId,
      recordingElapsed: Duration.zero,
      clearError: true,
    );

    try {
      await ref.read(sessionRepositoryProvider).markSessionRecording(
            sessionId: sessionId,
            deviceModel: caps.deviceModel,
            osVersion: caps.osVersion,
            config: config,
            lookParamsJson: state.colorGrade.encodeJson(),
            lutPath: state.colorGrade.activeLutFilePath ?? state.colorGrade.lutTitle,
          );
      await bridge.startRecording(config);
    } catch (e) {
      try {
        await ref.read(sessionRepositoryProvider).markSessionFailed(sessionId);
      } catch (_) {}
      state = state.copyWith(
        recordingState: RecordingLifecycleState.idle,
        clearSessionId: true,
        errorMessage: UserFacingMessages.friendlyError(e.toString()),
      );
    }
  }

  Future<RecordingSessionResult?> stopRecording({CaptureMode? mode}) async {
    if (!state.isRecordingActive) return null;
    state = state.copyWith(recordingState: RecordingLifecycleState.stopping);
    _recordingTicker?.cancel();
    _recordingTicker = null;
    _segmentStartedAt = null;
    _accumulatedBeforePause = Duration.zero;

    try {
      final result = await ref.read(cameraBridgeProvider).stopRecording();
      await _persistFinalizedResult(result);
      await _refreshStorageEstimate();
      state = state.copyWith(
        recordingState: RecordingLifecycleState.idle,
        clearSessionId: true,
        recordingElapsed: Duration.zero,
        audioLevelDb: -60.0,
        lastRecordingResult: result,
      );

      if (result.requiresPostExport && result.outputs.isNotEmpty) {
        final plan = DualTierResolver.resolvePlan(
          effectiveTier: state.activeDualTier,
          outputMode: RecordingOutputMode.dual,
          selectedWidth: state.selectedResolution.width,
          selectedHeight: state.selectedResolution.height,
          upscaleTierBPortrait: state.upscaleTierBPortrait,
          customAspectRatio: state.customAspectRatio,
        );
        unawaited(
          _runTierCPostExport(
            sessionId: result.sessionId,
            sourceFilePath: result.outputs.first.filePath,
            plan: plan,
          ),
        );
      }
      return result;
    } catch (e) {
      state = state.copyWith(
        recordingState: RecordingLifecycleState.idle,
        clearSessionId: true,
        errorMessage: UserFacingMessages.friendlyError(e.toString()),
      );
      return null;
    }
  }

  Future<void> _runTierCPostExport({
    required String sessionId,
    required String sourceFilePath,
    required DualOutputPlan plan,
  }) async {
    state = state.copyWith(tierCExportProgress: 0.0);
    try {
      final exported = await ref.read(cameraBridgeProvider).runTierCPostExport(
            PostExportRequest(
              sessionId: sessionId,
              sourceFilePath: sourceFilePath,
              targetWidth: plan.secondaryWidth,
              targetHeight: plan.secondaryHeight,
              videoBitrateBps: state.effectiveSecondaryBitrateBps(plan),
              codec: state.selectedCodec,
              crop: CropWindowConfig(
                centerX: state.cropCenterX,
                centerY: state.cropCenterY,
                zoom: state.cropZoom,
                targetAspectRatio: 9.0 / 16.0,
              ),
              saveToGallery: true,
            ),
          );
      await ref.read(sessionRepositoryProvider).appendOutputToSession(
            sessionId: sessionId,
            additionalOutput: RecordedOutputItem(
              role: exported.role,
              filePath: exported.filePath,
              galleryUri: exported.galleryUri,
              width: exported.width,
              height: exported.height,
              durationMs: exported.durationMs,
              fileSizeBytes: exported.fileSizeBytes,
              codec: exported.codec.name,
            ),
          );
      state = state.copyWith(clearTierCProgress: true);
    } catch (e) {
      state = state.copyWith(
        clearTierCProgress: true,
        errorMessage: UserFacingMessages.friendlyError(e.toString()),
      );
    }
  }

  Future<void> cancelTierCPostExport() async {
    try {
      await ref.read(cameraBridgeProvider).cancelTierCPostExport();
    } catch (_) {}
    state = state.copyWith(clearTierCProgress: true);
  }

  Future<void> stopPreview() async {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    if (state.isRecordingActive) {
      await stopRecording();
    }
    try {
      await ref.read(cameraBridgeProvider).stopPreview();
    } catch (_) {}
    state = state.copyWith(clearPreview: true, clearCountdown: true);
  }
}

final cameraEngineProvider =
    NotifierProvider<CameraEngineNotifier, CameraEngineState>(
  CameraEngineNotifier.new,
);

class CameraSkeletonUiState {
  const CameraSkeletonUiState({
    this.mode = CaptureMode.dual,
    this.showMiniPortraitPreview = false,
  });

  final CaptureMode mode;
  final bool showMiniPortraitPreview;

  CameraSkeletonUiState copyWith({
    CaptureMode? mode,
    bool? showMiniPortraitPreview,
  }) {
    return CameraSkeletonUiState(
      mode: mode ?? this.mode,
      showMiniPortraitPreview:
          showMiniPortraitPreview ?? this.showMiniPortraitPreview,
    );
  }
}

class CameraSkeletonUiNotifier extends Notifier<CameraSkeletonUiState> {
  @override
  CameraSkeletonUiState build() => const CameraSkeletonUiState();

  void setMode(CaptureMode mode) {
    state = state.copyWith(mode: mode);
  }

  void toggleMiniPortraitPreview() {
    state = state.copyWith(
      showMiniPortraitPreview: !state.showMiniPortraitPreview,
    );
  }
}

final cameraSkeletonUiProvider =
    NotifierProvider<CameraSkeletonUiNotifier, CameraSkeletonUiState>(
  CameraSkeletonUiNotifier.new,
);
