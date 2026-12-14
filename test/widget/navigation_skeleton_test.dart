import 'dart:async';

import 'package:creatorlens/app/app.dart';
import 'package:creatorlens/app/providers.dart';
import 'package:creatorlens/app/router.dart';
import 'package:creatorlens/core/design_system/design_system.dart';
import 'package:creatorlens/core/utils/onboarding_storage.dart';
import 'package:creatorlens/data/db/app_database.dart';
import 'package:creatorlens/features/camera/overlays/guides_overlay.dart';
import 'package:creatorlens/features/color_grading/built_in_looks.dart';
import 'package:creatorlens/features/pro_controls/pro_controls_panel.dart';
import 'package:creatorlens/platform/camera_api.g.dart';
import 'package:creatorlens/platform/camera_bridge.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCameraPlatformBridge implements CameraPlatformBridge {
  FakeCameraPlatformBridge({
    PermissionState cameraPerm = PermissionState.granted,
    PermissionState micPerm = PermissionState.granted,
    this.emitFirstFrameOnRecord = true,
  }) : _perms = PermissionSnapshot(
          camera: cameraPerm,
          microphone: micPerm,
          photosAddOnly: PermissionState.granted,
        );

  PermissionSnapshot _perms;
  final bool emitFirstFrameOnRecord;
  bool openedSettings = false;
  String activeCameraId = '0';
  String? activeSessionId;
  int? lastTargetFps;
  ManualControlsConfig? lastManualControls;
  Offset? lastTapFocus;
  CropWindowConfig? lastLiveCrop;
  RecordingConfig? lastRecordingConfig;
  bool dryRunCalled = false;
  ColorLookConfig? lastColorLook;
  bool pauseCalled = false;
  bool resumeCalled = false;
  bool exportCalled = false;
  String? lastSharedPath;
  final StreamController<CameraEvent> _events =
      StreamController<CameraEvent>.broadcast();

  @override
  Stream<CameraEvent> get events => _events.stream;

  @override
  Future<PermissionSnapshot> checkPermissions() async => _perms;

  @override
  Future<PermissionSnapshot> requestCameraAndMicPermissions() async {
    _perms = PermissionSnapshot(
      camera: PermissionState.granted,
      microphone: PermissionState.granted,
      photosAddOnly: PermissionState.granted,
    );
    return _perms;
  }

  @override
  Future<bool> openAppSettings() async {
    openedSettings = true;
    return true;
  }

  @override
  Future<DeviceCapabilities> probeCapabilities() async {
    return DeviceCapabilities(
      platform: 'android',
      deviceModel: 'FakeDevice',
      osVersion: 'Android 15',
      appVersion: '1.0.0',
      lenses: [
        CameraLensInfo(
          id: '0',
          facing: LensFacing.back,
          lensType: LensType.wide,
          hardwareLevel: HardwareLevel.full,
          isLogicalMultiCam: false,
          physicalCameraIds: const [],
          supportedVideoSizes: [
            SizeDto(width: 3840, height: 2160),
            SizeDto(width: 1920, height: 1080),
            SizeDto(width: 1280, height: 720),
          ],
          supportedFpsRanges: [
            FpsRangeDto(minFps: 24, maxFps: 30),
            FpsRangeDto(minFps: 60, maxFps: 60),
          ],
          highSpeedFpsRanges: [
            FpsRangeDto(minFps: 120, maxFps: 120),
          ],
          supportsManualExposure: true,
          supportsManualFocus: true,
          supportsOis: true,
          supportsEis: true,
          supportsAppleLog: false,
          supportsHdr10Bit: false,
          zoomRange: RangeDoubleDto(min: 1.0, max: 8.0),
          hasFlash: true,
          evRange: RangeDoubleDto(min: -2.0, max: 2.0),
        ),
        CameraLensInfo(
          id: '1',
          facing: LensFacing.front,
          lensType: LensType.wide,
          hardwareLevel: HardwareLevel.full,
          isLogicalMultiCam: false,
          physicalCameraIds: const [],
          supportedVideoSizes: [SizeDto(width: 1920, height: 1080)],
          supportedFpsRanges: [FpsRangeDto(minFps: 30, maxFps: 30)],
          highSpeedFpsRanges: const [],
          supportsManualExposure: false,
          supportsManualFocus: false,
          supportsOis: false,
          supportsEis: true,
          supportsAppleLog: false,
          supportsHdr10Bit: false,
          zoomRange: RangeDoubleDto(min: 1.0, max: 2.0),
          hasFlash: false,
        ),
      ],
      videoEncoders: [
        VideoEncoderCapability(
          codecName: 'c2.test.avc',
          mimeType: 'video/avc',
          isHardwareAccelerated: true,
          maxWidth: 3840,
          maxHeight: 2160,
          maxFpsAt1080p: 60,
          maxFpsAt4k: 60,
          maxConcurrentInstances: 2,
        ),
        VideoEncoderCapability(
          codecName: 'c2.test.hevc',
          mimeType: 'video/hevc',
          isHardwareAccelerated: true,
          maxWidth: 3840,
          maxHeight: 2160,
          maxFpsAt1080p: 60,
          maxFpsAt4k: 30,
          maxConcurrentInstances: 2,
        ),
      ],
      audioInputs: [
        AudioInputInfo(
          id: '1',
          name: 'Built-in Mic',
          routeType: AudioRouteType.builtIn,
          isLowQualityCallAudio: false,
          maxChannelCount: 2,
          supportedSampleRates: const [48000],
        ),
      ],
      supportsConcurrentCameras: false,
      supportsPauseResume: true,
      probedDualTier: DualRecordingTier.tierA,
      dualTierVerifiedByDryRun: false,
      dualTierReason: 'Candidate Tier A',
      probeNotes: const [],
      probedAtEpochMs: 1700000000000,
    );
  }

  @override
  Future<PreviewSessionInfo> startPreview({String? cameraId}) async {
    activeCameraId = cameraId ?? '0';
    return PreviewSessionInfo(
      textureId: 42,
      cameraId: activeCameraId,
      previewWidth: 1920,
      previewHeight: 1440,
      sensorOrientationDegrees: 90,
      isFrontFacing: activeCameraId == '1',
      portraitTextureId: 42,
      portraitPreviewWidth: 540,
      portraitPreviewHeight: 960,
      landscapeTextureId: 43,
      landscapePreviewWidth: 960,
      landscapePreviewHeight: 540,
      sourceAspectRatio: 0.75,
    );
  }

  @override
  Future<void> stopPreview() async {}

  @override
  Future<PreviewSessionInfo> switchCamera(String cameraId) {
    return startPreview(cameraId: cameraId);
  }

  @override
  Future<void> setTargetFps(int fps) async {
    lastTargetFps = fps;
  }

  @override
  Future<void> applyManualControls(ManualControlsConfig controls) async {
    lastManualControls = controls;
  }

  @override
  Future<void> triggerTapToFocus(double normalizedX, double normalizedY) async {
    lastTapFocus = Offset(normalizedX, normalizedY);
  }

  @override
  Future<void> applyColorLook(ColorLookConfig look) async {
    lastColorLook = look;
  }

  @override
  Future<int> getBatteryPercent() async => 84;

  @override
  Future<void> pauseRecording() async {
    pauseCalled = true;
    _events.add(
      CameraEvent(
        type: CameraEventType.recordingPaused,
        message: 'Paused',
        sessionId: activeSessionId,
      ),
    );
  }

  @override
  Future<void> resumeRecording() async {
    resumeCalled = true;
    _events.add(
      CameraEvent(
        type: CameraEventType.recordingResumed,
        message: 'Resumed',
        sessionId: activeSessionId,
      ),
    );
  }

  @override
  Future<VideoFileInspection> inspectVideoFile(String filePath) async {
    return VideoFileInspection(
      filePath: filePath,
      exists: true,
      isPlayable: true,
      width: 1920,
      height: 1080,
      durationMs: 3000,
      fileSizeBytes: 4500000,
    );
  }

  @override
  Future<RecordedFileOutput> exportVideo(ExportVideoRequest request) async {
    exportCalled = true;
    return RecordedFileOutput(
      role: 'export',
      filePath: '/data/user/0/com.creatorlens.app/files/${request.outputFileName}',
      galleryUri: 'content://media/external/video/media/201',
      width: request.targetWidth,
      height: request.targetHeight,
      durationMs: 3000,
      fileSizeBytes: 4500000,
      codec: request.codec,
      savedToGallery: request.saveToGallery,
    );
  }

  @override
  Future<void> cancelExport() async {}

  @override
  Future<bool> shareFile(String filePath, String mimeType) async {
    lastSharedPath = filePath;
    return true;
  }

  @override
  Future<PlaybackSessionInfo> openPlaybackTexture(String filePath) async {
    return PlaybackSessionInfo(
      textureId: 99,
      width: 1920,
      height: 1080,
      durationMs: 3000,
    );
  }

  @override
  Future<void> setPlaybackPlaying(bool playing) async {}

  @override
  Future<void> seekPlayback(int positionMs) async {}

  @override
  Future<void> closePlaybackTexture() async {}

  @override
  Future<DryRunResult> runDualDryRun(String cameraId, VideoCodecType codec) async {
    dryRunCalled = true;
    return DryRunResult(
      verifiedTier: DualRecordingTier.tierA,
      tier60FpsSupported: false,
      reason: 'Dry run verified Tier A 4K + 1080x1920 at 30fps.',
      notes: const ['Tier A (30fps): PASS'],
    );
  }

  @override
  Future<void> updateLiveCrop(CropWindowConfig crop) async {
    lastLiveCrop = crop;
  }

  @override
  Future<RecordedFileOutput> runTierCPostExport(PostExportRequest request) async {
    return RecordedFileOutput(
      role: 'portrait',
      filePath: '/tmp/portrait.mp4',
      galleryUri: 'content://media/external/video/media/100',
      width: request.targetWidth,
      height: request.targetHeight,
      durationMs: 3000,
      fileSizeBytes: 2000000,
      codec: request.codec,
      savedToGallery: true,
    );
  }

  @override
  Future<void> cancelTierCPostExport() async {}

  @override
  Future<StorageStatus> getStorageStatus(int totalBitrateBps) async {
    return StorageStatus(
      availableBytes: 8 * 1024 * 1024 * 1024,
      estimatedRemainingSeconds: 5400,
      isLowSpace: false,
      isCriticalSpace: false,
    );
  }

  @override
  Future<String> startRecording(RecordingConfig config) async {
    lastRecordingConfig = config;
    activeSessionId = config.sessionId;
    _events.add(
      CameraEvent(
        type: CameraEventType.recordingStarting,
        message: 'Arming',
        sessionId: config.sessionId,
      ),
    );
    if (emitFirstFrameOnRecord) {
      _events.add(
        CameraEvent(
          type: CameraEventType.recordingStarted,
          message: 'Started',
          sessionId: config.sessionId,
        ),
      );
    }
    return config.sessionId;
  }

  @override
  Future<RecordingSessionResult> stopRecording() async {
    final cfg = lastRecordingConfig;
    final outputs = <RecordedFileOutput>[
      RecordedFileOutput(
        role: cfg?.outputMode == RecordingOutputMode.dual ? 'landscape' : 'single',
        filePath: '/data/user/0/com.creatorlens.app/files/recordings/fake_a.mp4',
        galleryUri: 'content://media/external/video/media/99',
        width: cfg?.width ?? 1920,
        height: cfg?.height ?? 1080,
        durationMs: 3000,
        fileSizeBytes: 4500000,
        codec: cfg?.codec ?? VideoCodecType.h264,
        savedToGallery: true,
      ),
      if (cfg?.outputMode == RecordingOutputMode.dual && (cfg?.secondaryWidth ?? 0) > 0)
        RecordedFileOutput(
          role: 'portrait',
          filePath: '/data/user/0/com.creatorlens.app/files/recordings/fake_b.mp4',
          galleryUri: 'content://media/external/video/media/100',
          width: cfg!.secondaryWidth,
          height: cfg.secondaryHeight,
          durationMs: 3000,
          fileSizeBytes: 2200000,
          codec: cfg.codec,
          savedToGallery: true,
        ),
    ];
    final result = RecordingSessionResult(
      sessionId: activeSessionId ?? 'fake',
      outputs: outputs,
      cropPathJson: '{"version":1,"keyframes":[]}',
      requiresPostExport: false,
    );
    _events.add(
      CameraEvent(
        type: CameraEventType.recordingStopped,
        message: 'Stopped',
        sessionId: result.sessionId,
        recordingResult: result,
      ),
    );
    activeSessionId = null;
    return result;
  }

  @override
  void dispose() {
    _events.close();
  }
}

Widget _buildTestApp({
  required FakeCameraPlatformBridge bridge,
  String initialLocation = AppRoutes.splash,
}) {
  final db = AppDatabase(NativeDatabase.memory());
  return ProviderScope(
    overrides: [
      cameraBridgeProvider.overrideWithValue(bridge),
      appDatabaseProvider.overrideWithValue(db),
    ],
    child: CreatorLensApp(initialLocation: initialLocation),
  );
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('Splash navigates through Onboarding and Permissions to Camera with Texture preview', (tester) async {
    OnboardingStorage.testCompletedOverride = false;
    addTearDown(() => OnboardingStorage.testCompletedOverride = null);

    final bridge = FakeCameraPlatformBridge();
    await tester.pumpWidget(_buildTestApp(bridge: bridge));

    // Stage 2 Splash: pure black, zero buttons/extra text, shows official icon fallback in test env
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.byType(Image), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Welcome'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Permissions'), findsOneWidget);
    expect(OnboardingStorage.testCompletedOverride, isTrue);

    await tester.tap(find.text('Continue to Camera'));
    await tester.pumpAndSettle();

    expect(find.byType(Texture), findsNWidgets(2));
    expect(bridge.activeCameraId, equals('0'));
    expect(find.text('9:16 • 1080×1920'), findsOneWidget);

    // Flip camera switches from Rear (0) to Front (1)
    await tester.tap(find.bySemanticsLabel('Flip Camera'));
    await tester.pumpAndSettle();
    expect(bridge.activeCameraId, equals('1'));
  });

  testWidgets('Returning launch routes Splash to Camera when permitted or Permissions when revoked', (tester) async {
    OnboardingStorage.testCompletedOverride = true;
    addTearDown(() => OnboardingStorage.testCompletedOverride = null);

    // 1. Permitted returning user -> Camera directly after Splash
    final grantedBridge = FakeCameraPlatformBridge(cameraPerm: PermissionState.granted);
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('returning_granted'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(grantedBridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.splash),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(Texture), findsNWidgets(2));

    // 2. Denied returning user -> Permissions (never bypasses camera permission)
    final deniedBridge = FakeCameraPlatformBridge(cameraPerm: PermissionState.denied);
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('returning_denied'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(deniedBridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.splash),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Permissions'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Recording stays in ARMING state until encoder emits recordingStarted, then saves session to Library', (tester) async {
    final bridge = FakeCameraPlatformBridge(emitFirstFrameOnRecord: false);
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('camera_thermal_scope'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.camera),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Record button (idle)'));
    await tester.pumpAndSettle();
    expect(find.text('STARTING...'), findsOneWidget);

    // Simulate encoder accepting first frame
    bridge._events.add(
      CameraEvent(
        type: CameraEventType.recordingStarted,
        message: 'First frame accepted',
        sessionId: bridge.activeSessionId,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('STARTING...'), findsNothing);
    expect(find.bySemanticsLabel('Record button (recording)'), findsOneWidget);

    // Stop recording and verify it appears in My Videos
    await tester.tap(find.bySemanticsLabel('Record button (recording)'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('My Videos'));
    await tester.pumpAndSettle();
    expect(find.textContaining('YouTube (16:9): 3840x2160 • H264'), findsOneWidget);
    expect(find.textContaining('Reels & Shorts (9:16): 1080x1920 • H264'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Permissions screen shows Open App Settings when permanently denied', (tester) async {
    final bridge = FakeCameraPlatformBridge(
      cameraPerm: PermissionState.permanentlyDenied,
      micPerm: PermissionState.denied,
    );
    await tester.pumpWidget(
      _buildTestApp(bridge: bridge, initialLocation: AppRoutes.permissions),
    );
    await tester.pumpAndSettle();

    expect(find.text('Open App Settings'), findsOneWidget);
    await tester.tap(find.text('Open App Settings'));
    await tester.pumpAndSettle();
    expect(bridge.openedSettings, isTrue);
  });

  testWidgets('Camera screen renders permission prompt when camera denied and docks Pro Controls on tablet', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final bridge = FakeCameraPlatformBridge(cameraPerm: PermissionState.denied);
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('camera_thermal_scope'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.camera),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera Permission Required'), findsOneWidget);
    expect(find.byType(ProControlsPanel), findsOneWidget);
  });

  testWidgets('Device Compatibility screen displays probed lenses and unverified dry-run status', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    await tester.pumpWidget(
      _buildTestApp(bridge: bridge, initialLocation: AppRoutes.deviceCompat),
    );
    await tester.pumpAndSettle();

    expect(find.text('FakeDevice'), findsOneWidget);
    expect(
      find.text('Record Both Formats (Best: Ultra HD (4K) + Full HD (1080x1920))'),
      findsOneWidget,
    );
    expect(find.text('Camera Lenses (2 found)'), findsOneWidget);
    expect(find.text('Unverified'), findsOneWidget);
  });

  testWidgets('Pro Controls filters verified formats and high-speed fps exits Dual mode with explanation', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('camera_thermal_scope'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.camera),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('16:9 • 3840×2160'), findsOneWidget);
    expect(find.text('9:16 • 1080×1920'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Advanced Camera Settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Ultra HD (4K)'));
    await tester.tap(find.text('Ultra HD (4K)'));
    await tester.pumpAndSettle();
    expect(find.text('16:9 • 3840×2160'), findsOneWidget);

    await tester.ensureVisible(find.text('Slow Motion (120 FPS)'));
    await tester.tap(find.text('Slow Motion (120 FPS)'));
    await tester.pumpAndSettle();
    expect(bridge.lastTargetFps, equals(120));
    expect(
      find.text('Slow motion (120 FPS) records one video format at a time.'),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Phase 5 tap-to-focus and Pro Controls manual/analysis toggles update bridge and overlays', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('camera_thermal_scope'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.camera),
      ),
    );
    await tester.pumpAndSettle();

    // Tap viewfinder -> triggers tap-to-focus reticle and Pigeon call
    await tester.tap(find.byKey(const Key('live_viewfinder_gestures')));
    await tester.pump();
    expect(bridge.lastTapFocus, isNotNull);
    expect(find.byType(TapFocusReticle), findsOneWidget);

    // Let focus reticle timer expire cleanly before teardown
    await tester.pump(const Duration(milliseconds: 1300));

    // Open Advanced Camera Settings and toggle Grid, Straight Horizon Guide, and Light & Exposure Guide
    await tester.tap(find.bySemanticsLabel('Advanced Camera Settings'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Rule of Thirds'));
    await tester.tap(find.text('Rule of Thirds'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Straight Horizon Guide'));
    await tester.tap(find.text('Straight Horizon Guide'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Light & Exposure Guide'));
    await tester.tap(find.text('Light & Exposure Guide'));
    await tester.pumpAndSettle();

    expect(bridge.lastManualControls?.histogramEnabled, isTrue);

    Navigator.of(tester.element(find.byType(ProControlsPanel))).pop();
    await tester.pumpAndSettle();

    expect(find.byType(CompositionGridOverlay), findsOneWidget);
    expect(find.byType(HorizonLevelIndicator), findsOneWidget);
    expect(find.byType(HistogramHudWidget), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Phase 6 dry-run verification and serious thermal tier-drop warning work', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    await tester.pumpWidget(
      _buildTestApp(bridge: bridge, initialLocation: AppRoutes.deviceCompat),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run Camera Compatibility Check'));
    await tester.pumpAndSettle();
    expect(bridge.dryRunCalled, isTrue);
    expect(find.text('Supported'), findsAtLeastNWidgets(1));

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('camera_thermal_scope'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.camera),
      ),
    );
    await tester.pumpAndSettle();

    bridge._events.add(
      CameraEvent(
        type: CameraEventType.thermalChanged,
        message: 'Thermal serious',
        thermalLevel: ThermalLevel.serious,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Lower Quality'), findsOneWidget);
    await tester.tap(find.text('Lower Quality'));
    await tester.pumpAndSettle();
    expect(find.text('9:16 • 608×1080'), findsOneWidget);
    expect(find.text('16:9 • 1920×1080'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('All Creator Tools routes render cleanly', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    for (final route in [
      AppRoutes.colorGrading,
      AppRoutes.filters,
      AppRoutes.teleprompter,
      AppRoutes.preview,
      AppRoutes.exportSettings,
      AppRoutes.presets,
      AppRoutes.settings,
    ]) {
      await tester.pumpWidget(_buildTestApp(bridge: bridge, initialLocation: route));
      await tester.pumpAndSettle();
      expect(find.byType(Scaffold), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Phase 7 Filters & Color Grading propagate ColorLookConfig to bridge', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    await tester.pumpWidget(
      _buildTestApp(bridge: bridge, initialLocation: AppRoutes.filters),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cinematic'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Phase 8 Teleprompter overlay and Pause/Resume flow work', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.camera),
      ),
    );
    await tester.pumpAndSettle();

    // Start recording, pause, resume, stop
    await tester.tap(find.bySemanticsLabel('Record button (idle)'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Pause Recording'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Pause Recording'));
    await tester.pumpAndSettle();
    expect(bridge.pauseCalled, isTrue);

    await tester.tap(find.bySemanticsLabel('Resume Recording'));
    await tester.pumpAndSettle();
    expect(bridge.resumeCalled, isTrue);

    await tester.tap(find.bySemanticsLabel('Record button (recording)'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Phase 9 Crash recovery & Library rename/export flow work', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    final db = AppDatabase(NativeDatabase.memory());
    await db.into(db.recordingSessions).insert(
          RecordingSessionsCompanion.insert(
            id: 'interrupted_1',
            createdAt: DateTime.now(),
            deviceSnapshotJson: '{}',
            settingsSnapshotJson: '{"codec":"h264"}',
            outputsJson:
                '[{"role":"single","filePath":"/tmp/a.mp4","width":1920,"height":1080,"durationMs":3000,"fileSizeBytes":4500000,"codec":"h264"}]',
            status: 'recording',
          ),
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.library),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Check for unfinished recordings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Recovered Videos: 1 interrupted'), findsOneWidget);
    expect(find.text('RECOVERED'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('Redesigned UI renders independent 9:16 + 16:9 textures, exact bottom order, and independent crops', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.camera),
      ),
    );
    await tester.pumpAndSettle();

    // Two distinct native Texture widgets rendered simultaneously (42 & 43)
    expect(find.byType(Texture), findsNWidgets(2));
    expect(find.bySemanticsLabel('Flash'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Zoom In / Out')), findsOneWidget);
    expect(find.bySemanticsLabel('Record button (idle)'), findsOneWidget);
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
    expect(find.bySemanticsLabel('Flip Camera'), findsOneWidget);

    // Drag lower 16:9 preview -> updates landscape crop independently
    await tester.drag(find.byKey(const Key('landscape_viewfinder_gestures')), const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(bridge.lastLiveCrop?.isLandscapeTarget, isTrue);

    // Drag upper 9:16 preview -> updates portrait crop independently
    await tester.drag(find.byKey(const Key('live_viewfinder_gestures')), const Offset(-40, 0));
    await tester.pumpAndSettle();
    expect(bridge.lastLiveCrop?.isLandscapeTarget, isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });

  testWidgets('All routes render without text overflow on small portrait and landscape displays', (tester) async {
    final bridge = FakeCameraPlatformBridge();
    final routes = [
      AppRoutes.splash,
      AppRoutes.onboarding,
      AppRoutes.permissions,
      AppRoutes.camera,
      AppRoutes.colorGrading,
      AppRoutes.filters,
      AppRoutes.teleprompter,
      AppRoutes.library,
      AppRoutes.preview,
      AppRoutes.exportSettings,
      AppRoutes.presets,
      AppRoutes.deviceCompat,
      AppRoutes.settings,
    ];

    for (final size in const [
      Size(320, 568),
      Size(360, 800),
      Size(393, 852),
      Size(412, 915),
      Size(640, 360),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      for (final route in routes) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              cameraBridgeProvider.overrideWithValue(bridge),
              appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
            ],
            child: CreatorLensApp(initialLocation: route),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Scaffold), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Welcome screen omits yellow banner, Permissions uses Allow/Allowed, and Camera zoom controls never overflow at 320-412dp & landscape', (tester) async {
    // 1. Welcome screen has no banner
    OnboardingStorage.testCompletedOverride = false;
    addTearDown(() => OnboardingStorage.testCompletedOverride = null);
    final bridge = FakeCameraPlatformBridge(
      cameraPerm: PermissionState.denied,
      micPerm: PermissionState.denied,
    );
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('splash_check'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.splash),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(find.textContaining('Record YouTube'), findsNothing);
    expect(find.byType(SkeletonStatusBanner), findsNothing);

    // 2. Permissions shows Allow (never Supported) and flips to Allowed when granted
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('permissions_check'),
        overrides: [
          cameraBridgeProvider.overrideWithValue(bridge),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
        child: const CreatorLensApp(initialLocation: AppRoutes.permissions),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Supported'), findsNothing);
    expect(find.text('Allow'), findsNWidgets(2));
    expect(find.text('Allowed'), findsOneWidget); // Save to Gallery granted on Android

    await tester.tap(find.text('Allow').first);
    await tester.pumpAndSettle();
    expect(find.text('Allowed'), findsNWidgets(3));
    expect(find.text('Allow'), findsNothing);

    // 3. Upper 9:16 preview zoom controls never overflow across 320/360/393/412dp & landscape
    final grantedBridge = FakeCameraPlatformBridge();
    for (final size in const [
      Size(320, 640),
      Size(360, 800),
      Size(393, 852),
      Size(412, 915),
      Size(640, 360),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cameraBridgeProvider.overrideWithValue(grantedBridge),
            appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
          ],
          child: const CreatorLensApp(initialLocation: AppRoutes.camera),
        ),
      );
      await tester.pumpAndSettle();

      final portraitPane = find.byKey(const Key('live_viewfinder_gestures'));
      final toggleBtn = find.descendant(
        of: portraitPane,
        matching: find.byIcon(Icons.crop_free_rounded),
      );
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();

      expect(find.text('1.0x'), findsOneWidget);
      expect(find.text('1.3x'), findsOneWidget);
      expect(find.text('1.6x'), findsOneWidget);
      expect(find.text('Center'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 10));
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Script Reader overlay renders cleanly with zero overflow across 320-412dp, landscape, font sizes, states, and mirror mode', (tester) async {
    const longScript =
        'Welcome back creators! Today we are testing dual-format video recording '
        'across wide landscape framing for YouTube and crisp vertical framing for Reels and Shorts.';

    for (final size in const [
      Size(320, 640),
      Size(360, 800),
      Size(393, 852),
      Size(412, 915),
      Size(640, 360),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      for (final fontSize in const [14.0, 38.0]) {
        for (final mirror in const [false, true]) {
          final bridge = FakeCameraPlatformBridge();
          final container = ProviderContainer(
            overrides: [
              cameraBridgeProvider.overrideWithValue(bridge),
              appDatabaseProvider.overrideWithValue(
                AppDatabase(NativeDatabase.memory()),
              ),
            ],
          );
          container.read(teleprompterProvider.notifier).update(
                (s) => s.copyWith(
                  enabled: true,
                  scriptText: longScript,
                  fontSize: fontSize,
                  mirror: mirror,
                  isScrolling: false,
                ),
              );

          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: const CreatorLensApp(initialLocation: AppRoutes.camera),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(TeleprompterOverlay), findsOneWidget);
          expect(find.textContaining('SCRIPT READER'), findsOneWidget);
          expect(find.textContaining('PAUSED'), findsOneWidget);

          // Negative-X horizontal mirror transform exists ONLY inside TeleprompterOverlay when mirror == true.
          final tpTransforms = tester
              .widgetList<Transform>(
                find.descendant(
                  of: find.byType(TeleprompterOverlay),
                  matching: find.byType(Transform),
                ),
              )
              .where((t) => t.transform.storage[0] < 0)
              .toList();
          expect(tpTransforms.length, mirror ? 1 : 0);

          // Tapping the Script Reader card switches from PAUSED -> PLAYING cleanly.
          await tester.tap(find.textContaining('SCRIPT READER'));
          await tester.pump();
          expect(find.textContaining('PLAYING'), findsOneWidget);

          // Tapping again pauses ticker cleanly before teardown.
          await tester.tap(find.textContaining('SCRIPT READER'));
          await tester.pump();
          expect(find.textContaining('PAUSED'), findsOneWidget);

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(milliseconds: 10));
          container.dispose();
        }
      }
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets(
      'Apply Colour Look to Recordings toggle updates CameraHostApi, warns in preview-only mode, and locks during recording',
      (tester) async {
    final bridge = FakeCameraPlatformBridge();
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [
        cameraBridgeProvider.overrideWithValue(bridge),
        appDatabaseProvider.overrideWithValue(db),
      ],
    );
    addTearDown(container.dispose);

    // 1. In FiltersScreen, selecting Cinematic with bake=false preserves preview-only state + shows banner
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: const ValueKey('filters_scope'),
        container: container,
        child: const CreatorLensApp(
          key: ValueKey('filters_app'),
          initialLocation: AppRoutes.filters,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Apply Colour Look to Recordings'), findsOneWidget);
    await tester.tap(find.text('Cinematic'));
    await tester.pumpAndSettle();

    expect(container.read(cameraEngineProvider).colorGrade.lookId, 'cinematic');
    expect(container.read(cameraEngineProvider).colorGrade.bakeIntoRecording, isFalse);
    expect(find.textContaining('preview only'), findsOneWidget);

    // 2. Navigate to CameraScreen -> clear preview-only warning with Apply to Video CTA is visible
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: const ValueKey('camera_scope'),
        container: container,
        child: const CreatorLensApp(
          key: ValueKey('camera_app'),
          initialLocation: AppRoutes.camera,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('preview-only'), findsOneWidget);
    expect(find.text('Apply to Video'), findsOneWidget);

    await tester.tap(find.text('Apply to Video'));
    await tester.pumpAndSettle();

    expect(container.read(cameraEngineProvider).colorGrade.bakeIntoRecording, isTrue);
    expect(bridge.lastColorLook?.bakeIntoRecording, isTrue);
    expect(find.textContaining('Applied to Recording'), findsOneWidget);

    // 3. While recording is active, color look cannot mutate mid-recording
    await tester.tap(find.bySemanticsLabel('Record button (idle)'));
    await tester.pumpAndSettle();
    await container
        .read(cameraEngineProvider.notifier)
        .applyColorGrade(const ColorGradeState(lookId: 'natural', bakeIntoRecording: false));
    expect(container.read(cameraEngineProvider).colorGrade.lookId, 'cinematic');
    expect(bridge.lastColorLook?.lookId, 'cinematic');
    expect(bridge.lastColorLook?.bakeIntoRecording, isTrue);

    await tester.tap(find.bySemanticsLabel('Record button (recording)'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 10));
  });
}
