import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/bitrate_estimator.dart';
import '../../core/utils/timecode_formatter.dart';
import '../../platform/camera_api.g.dart';
import '../dual_recording/dual_tier_resolver.dart';
import '../pro_controls/pro_controls_panel.dart';
import '../pro_controls/video_format_resolver.dart';
import 'overlays/guides_overlay.dart';

class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen>
    with WidgetsBindingObserver {
  bool _showPortraitReframeBar = false;
  bool _showLandscapeReframeBar = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(cameraEngineProvider.notifier).initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final notifier = ref.read(cameraEngineProvider.notifier);
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      notifier.stopPreview();
    } else if (state == AppLifecycleState.resumed) {
      notifier.initialize();
    }
  }

  void _openProControls(BuildContext context) {
    showCreatorBottomSheet<void>(
      context: context,
      title: 'Advanced Camera Settings',
      child: const SingleChildScrollView(child: ProControlsPanel()),
    );
  }

  void _openModeSelectorSheet(
    BuildContext context,
    CameraEngineState engine,
    CameraEngineNotifier engineNotifier,
    CaptureMode currentMode,
    CameraSkeletonUiNotifier uiNotifier,
  ) {
    if (engine.isRecordingActive) return;
    showCreatorBottomSheet<void>(
      context: context,
      title: 'Recording Format',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in CaptureMode.values)
            ListTile(
              minTileHeight: CreatorSpacing.minTouchTarget,
              leading: Icon(
                mode == currentMode
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: mode == currentMode
                    ? CreatorColors.accent
                    : CreatorColors.textSecondary,
              ),
              title: Text(mode.label, style: CreatorTypography.body),
              onTap: () {
                if (mode == CaptureMode.dual && engine.selectedFps > 60) {
                  Navigator.pop(context);
                  showCreatorToast(
                    context,
                    'Slow motion (${engine.selectedFps} FPS) records one video format at a time. Lower Video Smoothness to 60 FPS or below to record both formats.',
                    isWarning: true,
                  );
                  return;
                }
                uiNotifier.setMode(mode);
                engineNotifier.updateLiveCrop(mode: mode);
                Navigator.pop(context);
              },
            ),
        ],
      ),
    );
  }

  void _openToolsAndSettingsMenu(BuildContext context) {
    showCreatorBottomSheet<void>(
      context: context,
      title: 'Tools & Settings',
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ToolLinkTile(
              icon: Icons.photo_library_outlined,
              title: 'My Videos',
              subtitle: 'Watch recordings, save videos & share MP4s',
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.library);
              },
            ),
            _ToolLinkTile(
              icon: Icons.settings_outlined,
              title: 'App Settings',
              subtitle: 'Recording timer, remote shutter & privacy',
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.settings);
              },
            ),
            _ToolLinkTile(
              icon: Icons.palette_outlined,
              title: 'Adjust Colors',
              subtitle: 'Fine-tune color look, compare & save',
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.colorGrading);
              },
            ),
            _ToolLinkTile(
              icon: Icons.filter_b_and_w_outlined,
              title: 'Color Looks & Presets',
              subtitle: '10 built-in looks & custom color presets',
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.filters);
              },
            ),
            _ToolLinkTile(
              icon: Icons.subtitles_outlined,
              title: 'Script Reader',
              subtitle: 'On-screen script while recording (never captured)',
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.teleprompter);
              },
            ),
            _ToolLinkTile(
              icon: Icons.bookmarks_outlined,
              title: 'Saved Camera Settings',
              subtitle: 'Save & load your favorite shoot setups',
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.presets);
              },
            ),
            _ToolLinkTile(
              icon: Icons.verified_user_outlined,
              title: 'Phone Capabilities',
              subtitle: 'See what cameras and video quality your phone supports',
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.deviceCompat);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onRecordPressed(
    BuildContext context,
    CameraEngineState engine,
    CameraEngineNotifier engineNotifier,
    CaptureMode mode,
  ) async {
    if (engine.isRecordingActive) {
      final result = await engineNotifier.stopRecording(mode: mode);
      if (!context.mounted) return;
      if (result != null && result.outputs.isNotEmpty) {
        final primary = result.outputs.first;
        final durationSec = (primary.durationMs / 1000.0).toStringAsFixed(1);
        final countLabel = result.outputs.length >= 2
            ? 'YouTube + Reels/Shorts'
            : '${primary.width}x${primary.height}';
        final galleryInfo = result.outputs.every((o) => o.savedToGallery)
            ? 'Saved to Gallery'
            : 'Saved in app folder';
        showCreatorToast(
          context,
          result.requiresPostExport
              ? 'Video saved; preparing Reels & Shorts version...'
              : '$galleryInfo ($countLabel, ${durationSec}s)',
        );
      }
      return;
    }

    if (engine.preview == null) {
      showCreatorToast(
        context,
        'Wait for the live camera preview before recording.',
        isWarning: true,
      );
      return;
    }

    await engineNotifier.startRecordingWithCountdown(mode);
    if (!context.mounted) return;
    final err = ref.read(cameraEngineProvider).errorMessage;
    if (err != null) {
      showCreatorToast(context, err, isWarning: true);
    }
  }

  String _aspectChipLabel(CaptureMode mode) {
    return switch (mode) {
      CaptureMode.dual => '9:16',
      CaptureMode.landscape => '16:9',
      CaptureMode.portrait => '9:16 Only',
      CaptureMode.square => '1:1',
      CaptureMode.custom => 'Custom',
    };
  }

  String _compactResolutionLabel(VideoResolutionOption res) {
    return switch (res) {
      VideoResolutionOption.p720 => '720p',
      VideoResolutionOption.p1080 => '1080p',
      VideoResolutionOption.p2k => '2K',
      VideoResolutionOption.p4k => '4K',
    };
  }

  List<double> _availableZoomOptions(CameraEngineState engine) {
    final active = engine.activeLens;
    final caps = engine.capabilities;
    if (active == null) return const [1.0];

    final options = <double>[];
    final hasUltraWide = caps?.lenses.any(
          (l) => l.facing == active.facing && l.lensType == LensType.ultraWide,
        ) ??
        false;
    if (hasUltraWide || active.zoomRange.min <= 0.65) {
      options.add(0.5);
    }
    options.add(1.0);
    if (active.zoomRange.max >= 2.0) options.add(2.0);
    if (active.zoomRange.max >= 3.0) options.add(3.0);
    return options;
  }

  @override
  Widget build(BuildContext context) {
    final uiState = ref.watch(cameraSkeletonUiProvider);
    final uiNotifier = ref.read(cameraSkeletonUiProvider.notifier);
    final engine = ref.watch(cameraEngineProvider);
    final engineNotifier = ref.read(cameraEngineProvider.notifier);

    final recordButtonState = switch (engine.recordingState) {
      RecordingLifecycleState.idle => RecordButtonState.idle,
      RecordingLifecycleState.starting ||
      RecordingLifecycleState.paused => RecordButtonState.paused,
      RecordingLifecycleState.recording ||
      RecordingLifecycleState.stopping => RecordButtonState.recording,
    };

    final plan = DualTierResolver.resolvePlan(
      effectiveTier: engine.activeDualTier,
      outputMode: uiState.mode.outputMode,
      selectedWidth: engine.selectedResolution.width,
      selectedHeight: engine.selectedResolution.height,
      upscaleTierBPortrait: engine.upscaleTierBPortrait,
      customAspectRatio: engine.customAspectRatio,
    );

    final tpState = ref.watch(teleprompterProvider);
    final tpNotifier = ref.read(teleprompterProvider.notifier);
    final lens = engine.activeLens;
    final zoomOptions = _availableZoomOptions(engine);

    return Scaffold(
      backgroundColor: CreatorColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 840;
            final isLandscapeViewport = constraints.maxWidth > constraints.maxHeight;

            final topSection = _MinimalCameraTopBar(
              aspectLabel: _aspectChipLabel(uiState.mode),
              subFormatLabel:
                  '${_compactResolutionLabel(engine.selectedResolution)} • ${engine.selectedFps} FPS',
              engine: engine,
              onSelectMode: () => _openModeSelectorSheet(
                context,
                engine,
                engineNotifier,
                uiState.mode,
                uiNotifier,
              ),
              onOpenLibrary: () => context.push(AppRoutes.library),
              onOpenProSettings: () => _openProControls(context),
            );

            final mainColumn = Column(
              children: [
                topSection,
                if (engine.thermalWarningMessage != null)
                  _AlertStrip(
                    icon: Icons.thermostat_rounded,
                    message: engine.thermalWarningMessage!,
                    actionLabel: engine.thermalLevel == ThermalLevel.serious
                        ? 'Lower Quality'
                        : null,
                    onAction: engineNotifier.dropDualTierForThermal,
                  ),
                if (engine.isLowBattery)
                  _AlertStrip(
                    icon: Icons.battery_alert_rounded,
                    message:
                        'Low battery (${engine.batteryPercent}%). Connect power soon.',
                  ),
                if (!engine.colorGrade.isIdentity)
                  _ColorLookRecordingBanner(
                    lookLabel: engine.colorGrade.displayLabel,
                    strengthPercent:
                        (engine.colorGrade.lutIntensity * 100).round(),
                    bakeIntoRecording: engine.colorGrade.bakeIntoRecording,
                    isRecordingActive: engine.isRecordingActive,
                    onOpenFilters: () => context.push(AppRoutes.filters),
                    onEnableBake: () => engineNotifier.applyColorGrade(
                      engine.colorGrade.copyWith(bakeIntoRecording: true),
                    ),
                  ),
                if (engine.tierCExportProgress != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CreatorSpacing.s12,
                      0,
                      CreatorSpacing.s12,
                      CreatorSpacing.s4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: engine.tierCExportProgress,
                            color: CreatorColors.accent,
                            backgroundColor: CreatorColors.surface,
                          ),
                        ),
                        TextButton(
                          onPressed: engineNotifier.cancelTierCPostExport,
                          child: const Text('Cancel'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: CreatorSpacing.s12,
                      vertical: CreatorSpacing.s4,
                    ),
                    child: _DualPreviewStage(
                      mode: uiState.mode,
                      isLandscapeLayout: isLandscapeViewport,
                      engine: engine,
                      plan: plan,
                      teleprompter: tpState,
                      showPortraitReframe: _showPortraitReframeBar,
                      showLandscapeReframe: _showLandscapeReframeBar,
                      onTogglePortraitReframe: () => setState(
                        () => _showPortraitReframeBar = !_showPortraitReframeBar,
                      ),
                      onToggleLandscapeReframe: () => setState(
                        () => _showLandscapeReframeBar = !_showLandscapeReframeBar,
                      ),
                      onResetPortraitCrop: () => engineNotifier.resetCrop(
                        mode: uiState.mode,
                        isLandscapeTarget: false,
                      ),
                      onResetLandscapeCrop: () => engineNotifier.resetCrop(
                        mode: uiState.mode,
                        isLandscapeTarget: true,
                      ),
                      onDragPortraitCrop: (dx, dy) => engineNotifier.updateLiveCrop(
                        centerX: engine.cropCenterX - dx,
                        centerY: engine.cropCenterY - dy,
                        mode: uiState.mode,
                        isLandscapeTarget: false,
                      ),
                      onDragLandscapeCrop: (dx, dy) => engineNotifier.updateLiveCrop(
                        centerX: engine.landscapeCropCenterX - dx,
                        centerY: engine.landscapeCropCenterY - dy,
                        mode: uiState.mode,
                        isLandscapeTarget: true,
                      ),
                      onPortraitCropZoom: (z) => engineNotifier.updateLiveCrop(
                        zoom: z,
                        mode: uiState.mode,
                        isLandscapeTarget: false,
                      ),
                      onLandscapeCropZoom: (z) => engineNotifier.updateLiveCrop(
                        zoom: z,
                        mode: uiState.mode,
                        isLandscapeTarget: true,
                      ),
                      onTapFocus: engineNotifier.tapToFocus,
                      onPinchZoom: (z) => engineNotifier.selectZoomPreset(z),
                      onToggleTeleprompterScroll: () => tpNotifier.update(
                        (s) => s.copyWith(isScrolling: !s.isScrolling),
                      ),
                      onDragTeleprompter: (frac) => tpNotifier.update(
                        (s) => s.copyWith(topOffsetFraction: frac),
                      ),
                      onOpenPermissions: () => context.push(AppRoutes.permissions),
                      onRetryInit: () => engineNotifier.initialize(),
                    ),
                  ),
                ),
                _MinimalBottomControls(
                  recordState: recordButtonState,
                  isPaused: engine.recordingState == RecordingLifecycleState.paused,
                  canPauseResume: engine.isRecordingActive &&
                      (engine.capabilities?.supportsPauseResume ?? false),
                  canRecord: engine.preview != null &&
                      engine.recordingState != RecordingLifecycleState.stopping,
                  torchEnabled: engine.manualControls.torchEnabled,
                  hasFlash: lens?.hasFlash ?? false,
                  currentZoom: engine.manualControls.zoomRatio,
                  zoomOptions: zoomOptions,
                  onToggleFlash: () => engineNotifier.updateManualControls(
                    (c) => ManualControlsConfig(
                      zoomRatio: c.zoomRatio,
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
                      torchEnabled: !c.torchEnabled,
                      mirrorFrontPreview: c.mirrorFrontPreview,
                      focusPeakingEnabled: c.focusPeakingEnabled,
                      zebrasEnabled: c.zebrasEnabled,
                      zebraThreshold: c.zebraThreshold,
                      histogramEnabled: c.histogramEnabled,
                    ),
                  ),
                  onSelectZoom: engineNotifier.selectZoomPreset,
                  onRecordTap: () => _onRecordPressed(
                    context,
                    engine,
                    engineNotifier,
                    uiState.mode,
                  ),
                  onPauseResumeTap: engineNotifier.pauseOrResumeRecording,
                  onOpenSettings: () => _openToolsAndSettingsMenu(context),
                  onFlipCamera: () async {
                    await engineNotifier.flipCamera();
                    if (!context.mounted) return;
                    final err = ref.read(cameraEngineProvider).errorMessage;
                    if (err != null) {
                      showCreatorToast(context, err, isWarning: true);
                    }
                  },
                ),
              ],
            );

            if (!isWide) return mainColumn;

            return Row(
              children: [
                Expanded(child: mainColumn),
                Material(
                  color: CreatorColors.surface,
                  child: Container(
                    width: 340,
                    decoration: const BoxDecoration(
                      border: Border(
                        left: BorderSide(color: CreatorColors.border),
                      ),
                    ),
                    child: const SingleChildScrollView(
                      padding: EdgeInsets.all(CreatorSpacing.s16),
                      child: ProControlsPanel(),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MinimalCameraTopBar extends StatelessWidget {
  const _MinimalCameraTopBar({
    required this.aspectLabel,
    required this.subFormatLabel,
    required this.engine,
    required this.onSelectMode,
    required this.onOpenLibrary,
    required this.onOpenProSettings,
  });

  final String aspectLabel;
  final String subFormatLabel;
  final CameraEngineState engine;
  final VoidCallback onSelectMode;
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenProSettings;

  @override
  Widget build(BuildContext context) {
    final isRecording = engine.recordingState == RecordingLifecycleState.recording;
    final isPaused = engine.recordingState == RecordingLifecycleState.paused;
    final isStarting = engine.recordingState == RecordingLifecycleState.starting;
    final timecode = TimecodeFormatter.formatDuration(engine.recordingElapsed);
    final storage = engine.storageStatus;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: CreatorSpacing.s12,
        vertical: CreatorSpacing.s8,
      ),
      child: Row(
        children: [
          // Top-left: Aspect ratio indicator pill + CreatorLENS branding dot
          InkWell(
            onTap: engine.isRecordingActive ? null : onSelectMode,
            borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: CreatorSpacing.s12),
              decoration: BoxDecoration(
                color: CreatorColors.surface,
                borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
                border: Border.all(
                  color: CreatorColors.accent.withValues(alpha: 0.7),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: CreatorColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: CreatorSpacing.s8),
                  Text(
                    aspectLabel,
                    style: CreatorTypography.mono(
                      size: 13,
                      color: CreatorColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: CreatorSpacing.s4),
                  const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: CreatorColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: CreatorSpacing.s8),
          Expanded(
            child: Center(
              child: (isRecording || isPaused || isStarting)
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: CreatorSpacing.s12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: CreatorColors.recordRed.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
                        border: Border.all(color: CreatorColors.recordRed),
                      ),
                      child: Text(
                        isStarting
                            ? 'STARTING...'
                            : (isPaused ? '$timecode PAUSED' : timecode),
                        style: CreatorTypography.mono(
                          size: 13,
                          color: isPaused
                              ? CreatorColors.warningAmber
                              : CreatorColors.recordRed,
                        ),
                      ),
                    )
                  : Text(
                      storage != null
                          ? '$subFormatLabel • ${BitrateEstimator.formatBytesCompact(storage.availableBytes)}'
                          : subFormatLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CreatorTypography.mono(
                        size: 11,
                        color: CreatorColors.textSecondary,
                      ),
                    ),
            ),
          ),
          CreatorCircleIconButton(
            icon: Icons.photo_library_outlined,
            label: 'My Videos',
            onPressed: engine.isRecordingActive ? null : onOpenLibrary,
          ),
          const SizedBox(width: CreatorSpacing.s8),
          // Top-right: Advanced camera settings button
          CreatorCircleIconButton(
            icon: Icons.tune_rounded,
            label: 'Advanced Camera Settings',
            onPressed: onOpenProSettings,
          ),
        ],
      ),
    );
  }
}

class _DualPreviewStage extends StatefulWidget {
  const _DualPreviewStage({
    required this.mode,
    required this.isLandscapeLayout,
    required this.engine,
    required this.plan,
    required this.teleprompter,
    required this.showPortraitReframe,
    required this.showLandscapeReframe,
    required this.onTogglePortraitReframe,
    required this.onToggleLandscapeReframe,
    required this.onResetPortraitCrop,
    required this.onResetLandscapeCrop,
    required this.onDragPortraitCrop,
    required this.onDragLandscapeCrop,
    required this.onPortraitCropZoom,
    required this.onLandscapeCropZoom,
    required this.onTapFocus,
    required this.onPinchZoom,
    required this.onToggleTeleprompterScroll,
    required this.onDragTeleprompter,
    required this.onOpenPermissions,
    required this.onRetryInit,
  });

  final CaptureMode mode;
  final bool isLandscapeLayout;
  final CameraEngineState engine;
  final DualOutputPlan plan;
  final TeleprompterState teleprompter;
  final bool showPortraitReframe;
  final bool showLandscapeReframe;
  final VoidCallback onTogglePortraitReframe;
  final VoidCallback onToggleLandscapeReframe;
  final VoidCallback onResetPortraitCrop;
  final VoidCallback onResetLandscapeCrop;
  final void Function(double deltaU, double deltaV) onDragPortraitCrop;
  final void Function(double deltaU, double deltaV) onDragLandscapeCrop;
  final ValueChanged<double> onPortraitCropZoom;
  final ValueChanged<double> onLandscapeCropZoom;
  final ValueChanged<Offset> onTapFocus;
  final ValueChanged<double> onPinchZoom;
  final VoidCallback onToggleTeleprompterScroll;
  final ValueChanged<double> onDragTeleprompter;
  final VoidCallback onOpenPermissions;
  final VoidCallback onRetryInit;

  @override
  State<_DualPreviewStage> createState() => _DualPreviewStageState();
}

class _DualPreviewStageState extends State<_DualPreviewStage> {
  double _baseZoomOnPinchStart = 1.0;

  @override
  Widget build(BuildContext context) {
    final engine = widget.engine;
    final preview = engine.preview;

    if (preview == null) {
      final permDenied = engine.permissions != null &&
          engine.permissions!.camera != PermissionState.granted;
      return Container(
        decoration: BoxDecoration(
          color: CreatorColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: CreatorColors.border),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(CreatorSpacing.s24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (engine.isInitializing)
                  const CircularProgressIndicator()
                else
                  const Icon(
                    Icons.videocam_off_outlined,
                    size: 40,
                    color: CreatorColors.textSecondary,
                  ),
                const SizedBox(height: CreatorSpacing.s12),
                Text(
                  permDenied
                      ? 'Camera Permission Required'
                      : (engine.isInitializing
                          ? 'Starting Camera...'
                          : 'Camera Preview Unavailable'),
                  style: CreatorTypography.title,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: CreatorSpacing.s8),
                Text(
                  engine.errorMessage ??
                      (permDenied
                          ? 'CREATORLENS needs camera access to show the live preview and record videos.'
                          : 'Waiting for your phone camera to become ready.'),
                  style: CreatorTypography.caption,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: CreatorSpacing.s16),
                if (permDenied)
                  ElevatedButton(
                    onPressed: widget.onOpenPermissions,
                    child: const Text('Allow Camera Access'),
                  )
                else if (!engine.isInitializing)
                  OutlinedButton(
                    onPressed: widget.onRetryInit,
                    child: const Text('Try Again'),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final portraitTexId = preview.portraitTextureId ?? preview.textureId;
    final landscapeTexId = preview.landscapeTextureId ?? preview.textureId;
    final portraitLabel = widget.plan.secondaryWidth > 0
        ? '9:16 • ${widget.plan.secondaryWidth}×${widget.plan.secondaryHeight}'
        : '9:16 PORTRAIT';
    final landscapeLabel =
        '16:9 • ${widget.plan.primaryWidth}×${widget.plan.primaryHeight}';

    final upperPortraitPane = _LiveCropPreviewPane(
      paneKey: const Key('live_viewfinder_gestures'),
      textureId: portraitTexId,
      aspectRatio: 9.0 / 16.0,
      badgeLabel: portraitLabel,
      cropZoom: engine.cropZoom,
      showReframeBar: widget.showPortraitReframe,
      onToggleReframe: widget.onTogglePortraitReframe,
      onResetCrop: widget.onResetPortraitCrop,
      onZoomChanged: widget.onPortraitCropZoom,
      onDragNormalized: widget.onDragPortraitCrop,
      onTapFocus: widget.onTapFocus,
      onScaleStart: () =>
          _baseZoomOnPinchStart = engine.manualControls.zoomRatio,
      onScaleUpdate: (scale) {
        if ((scale - 1.0).abs() > 0.03) {
          widget.onPinchZoom(_baseZoomOnPinchStart * scale);
        }
      },
      extraOverlays: [
        CompositionGridOverlay(gridType: engine.gridType),
        SafeAreaOverlay(guideKey: engine.safeAreaGuide.name),
        if (engine.showLevelIndicator)
          HorizonLevelIndicator(angleDegrees: engine.levelDegrees),
        if (engine.lastFocusTap != null)
          TapFocusReticle(normalizedPoint: engine.lastFocusTap!),
        if (engine.manualControls.histogramEnabled)
          Positioned(
            right: CreatorSpacing.s8,
            bottom: CreatorSpacing.s8,
            child: HistogramHudWidget(bins: engine.histogramBins),
          ),
        if (widget.teleprompter.enabled)
          TeleprompterOverlay(
            scriptText: widget.teleprompter.scriptText,
            scrollSpeed: widget.teleprompter.scrollSpeed,
            fontSize: widget.teleprompter.fontSize,
            lineHeight: widget.teleprompter.lineHeight,
            mirror: widget.teleprompter.mirror,
            opacity: widget.teleprompter.opacity,
            isScrolling: widget.teleprompter.isScrolling,
            topOffsetFraction: widget.teleprompter.topOffsetFraction,
            onToggleScrolling: widget.onToggleTeleprompterScroll,
            onDragFraction: widget.onDragTeleprompter,
          ),
        if (engine.countdownRemaining != null)
          Center(
            child: Container(
              width: 84,
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: CreatorColors.background.withValues(alpha: 0.78),
                shape: BoxShape.circle,
                border: Border.all(color: CreatorColors.accent, width: 2.5),
              ),
              child: Text(
                '${engine.countdownRemaining}',
                style: CreatorTypography.mono(
                  size: 36,
                  color: CreatorColors.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );

    final lowerLandscapePane = _LiveCropPreviewPane(
      paneKey: const Key('landscape_viewfinder_gestures'),
      textureId: landscapeTexId,
      aspectRatio: 16.0 / 9.0,
      badgeLabel: landscapeLabel,
      cropZoom: engine.landscapeCropZoom,
      showReframeBar: widget.showLandscapeReframe,
      onToggleReframe: widget.onToggleLandscapeReframe,
      onResetCrop: widget.onResetLandscapeCrop,
      onZoomChanged: widget.onLandscapeCropZoom,
      onDragNormalized: widget.onDragLandscapeCrop,
      onTapFocus: widget.onTapFocus,
      extraOverlays: [
        if (engine.isRecordingActive)
          Positioned(
            right: CreatorSpacing.s8,
            bottom: CreatorSpacing.s8,
            child: _AudioLevelMeterPill(audioLevelDb: engine.audioLevelDb),
          ),
      ],
    );

    if (widget.mode == CaptureMode.portrait) {
      return Center(child: upperPortraitPane);
    }
    if (widget.mode == CaptureMode.landscape) {
      return Center(child: lowerLandscapePane);
    }
    if (widget.mode == CaptureMode.square || widget.mode == CaptureMode.custom) {
      return Center(
        child: _LiveCropPreviewPane(
          paneKey: const Key('live_viewfinder_gestures'),
          textureId: portraitTexId,
          aspectRatio: widget.engine.targetAspectForMode(widget.mode),
          badgeLabel: widget.mode.label,
          cropZoom: engine.cropZoom,
          showReframeBar: widget.showPortraitReframe,
          onToggleReframe: widget.onTogglePortraitReframe,
          onResetCrop: widget.onResetPortraitCrop,
          onZoomChanged: widget.onPortraitCropZoom,
          onDragNormalized: widget.onDragPortraitCrop,
          onTapFocus: widget.onTapFocus,
          extraOverlays: const [],
        ),
      );
    }

    // Default Dual 9:16 + 16:9 layout: stacked in portrait, side-by-side in landscape
    if (widget.isLandscapeLayout) {
      return Row(
        children: [
          Expanded(flex: 4, child: Center(child: upperPortraitPane)),
          const SizedBox(width: CreatorSpacing.s12),
          Expanded(flex: 6, child: Center(child: lowerLandscapePane)),
        ],
      );
    }

    return Column(
      children: [
        Expanded(flex: 11, child: Center(child: upperPortraitPane)),
        const SizedBox(height: CreatorSpacing.s8),
        Expanded(flex: 7, child: Center(child: lowerLandscapePane)),
      ],
    );
  }
}

class _LiveCropPreviewPane extends StatelessWidget {
  const _LiveCropPreviewPane({
    required this.paneKey,
    required this.textureId,
    required this.aspectRatio,
    required this.badgeLabel,
    required this.cropZoom,
    required this.showReframeBar,
    required this.onToggleReframe,
    required this.onResetCrop,
    required this.onZoomChanged,
    required this.onDragNormalized,
    required this.onTapFocus,
    this.onScaleStart,
    this.onScaleUpdate,
    this.extraOverlays = const [],
  });

  final Key paneKey;
  final int textureId;
  final double aspectRatio;
  final String badgeLabel;
  final double cropZoom;
  final bool showReframeBar;
  final VoidCallback onToggleReframe;
  final VoidCallback onResetCrop;
  final ValueChanged<double> onZoomChanged;
  final void Function(double deltaU, double deltaV) onDragNormalized;
  final ValueChanged<Offset> onTapFocus;
  final VoidCallback? onScaleStart;
  final ValueChanged<double>? onScaleUpdate;
  final List<Widget> extraOverlays;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Container(
        decoration: BoxDecoration(
          color: CreatorColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: showReframeBar
                ? CreatorColors.accent
                : CreatorColors.border,
            width: showReframeBar ? 1.5 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = math.max(1.0, constraints.maxWidth);
            final h = math.max(1.0, constraints.maxHeight);
            return GestureDetector(
              key: paneKey,
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                onTapFocus(
                  Offset(
                    (details.localPosition.dx / w).clamp(0.0, 1.0),
                    (details.localPosition.dy / h).clamp(0.0, 1.0),
                  ),
                );
              },
              onScaleStart: (_) => onScaleStart?.call(),
              onScaleUpdate: (details) {
                if (details.pointerCount >= 2 && onScaleUpdate != null) {
                  onScaleUpdate!(details.scale);
                } else if (details.focalPointDelta != Offset.zero) {
                  onDragNormalized(
                    details.focalPointDelta.dx / w,
                    -details.focalPointDelta.dy / h,
                  );
                }
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Texture(textureId: textureId),
                  ...extraOverlays,
                  // Top row: Aspect badge on left, Reframe button on right (never overlaps on narrow 9:16)
                  Positioned(
                    left: CreatorSpacing.s8,
                    right: CreatorSpacing.s8,
                    top: CreatorSpacing.s8,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: CreatorSpacing.s8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: CreatorColors.background
                                  .withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(
                                CreatorSpacing.pillRadius,
                              ),
                            ),
                            child: Text(
                              badgeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: CreatorTypography.mono(
                                size: 10,
                                color: CreatorColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          fit: FlexFit.loose,
                          child: GestureDetector(
                            onTap: onToggleReframe,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: w < 120 ? 6 : CreatorSpacing.s8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: showReframeBar
                                    ? CreatorColors.accent
                                    : CreatorColors.background
                                        .withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(
                                  CreatorSpacing.pillRadius,
                                ),
                                border: Border.all(
                                  color: showReframeBar
                                      ? CreatorColors.accentActive
                                      : CreatorColors.border,
                                ),
                              ),
                              child: w < 120
                                  ? const Icon(
                                      Icons.crop_free_rounded,
                                      size: 12,
                                      color: CreatorColors.textPrimary,
                                    )
                                  : Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.crop_free_rounded,
                                          size: 12,
                                          color: CreatorColors.textPrimary,
                                        ),
                                        const SizedBox(width: 3),
                                        Flexible(
                                          child: Text(
                                            w < 260 ? 'Frame' : 'Adjust Framing',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                CreatorTypography.caption.copyWith(
                                              color: CreatorColors.textPrimary,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (showReframeBar)
                    Positioned(
                      left: CreatorSpacing.s8,
                      right: CreatorSpacing.s8,
                      bottom: CreatorSpacing.s8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: CreatorSpacing.s8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: CreatorColors.background.withValues(alpha: 0.82),
                          borderRadius:
                              BorderRadius.circular(CreatorSpacing.cardRadius),
                          border: Border.all(color: CreatorColors.border),
                        ),
                        child: w < 190
                            ? SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final z in const [1.0, 1.3, 1.6]) ...[
                                      InkWell(
                                        onTap: () => onZoomChanged(z),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 4,
                                          ),
                                          child: Text(
                                            '${z.toStringAsFixed(1)}x',
                                            style: CreatorTypography.mono(
                                              size: 11,
                                              color: (cropZoom - z).abs() < 0.08
                                                  ? CreatorColors.accentActive
                                                  : CreatorColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                    InkWell(
                                      onTap: onResetCrop,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          'Center',
                                          style: CreatorTypography.caption
                                              .copyWith(
                                            color: CreatorColors.accentActive,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          for (final z
                                              in const [1.0, 1.3, 1.6]) ...[
                                            InkWell(
                                              onTap: () => onZoomChanged(z),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 4,
                                                ),
                                                child: Text(
                                                  '${z.toStringAsFixed(1)}x',
                                                  style: CreatorTypography.mono(
                                                    size: 11,
                                                    color:
                                                        (cropZoom - z).abs() <
                                                                0.08
                                                            ? CreatorColors
                                                                .accentActive
                                                            : CreatorColors
                                                                .textSecondary,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  InkWell(
                                    onTap: onResetCrop,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        'Center',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            CreatorTypography.caption.copyWith(
                                          color: CreatorColors.accentActive,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MinimalBottomControls extends StatelessWidget {
  const _MinimalBottomControls({
    required this.recordState,
    required this.isPaused,
    required this.canPauseResume,
    required this.canRecord,
    required this.torchEnabled,
    required this.hasFlash,
    required this.currentZoom,
    required this.zoomOptions,
    required this.onToggleFlash,
    required this.onSelectZoom,
    required this.onRecordTap,
    required this.onPauseResumeTap,
    required this.onOpenSettings,
    required this.onFlipCamera,
  });

  final RecordButtonState recordState;
  final bool isPaused;
  final bool canPauseResume;
  final bool canRecord;
  final bool torchEnabled;
  final bool hasFlash;
  final double currentZoom;
  final List<double> zoomOptions;
  final VoidCallback onToggleFlash;
  final ValueChanged<double> onSelectZoom;
  final VoidCallback onRecordTap;
  final VoidCallback onPauseResumeTap;
  final VoidCallback onOpenSettings;
  final VoidCallback onFlipCamera;

  @override
  Widget build(BuildContext context) {
    final recordingBusy = recordState != RecordButtonState.idle;
    final nextZoom = zoomOptions.isEmpty
        ? 1.0
        : zoomOptions[
            (zoomOptions.indexWhere((z) => (z - currentZoom).abs() < 0.15) + 1) %
                zoomOptions.length];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CreatorSpacing.s12,
        CreatorSpacing.s8,
        CreatorSpacing.s12,
        CreatorSpacing.s16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (zoomOptions.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: CreatorSpacing.s8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final z in zoomOptions) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        onTap: () => onSelectZoom(z),
                        borderRadius:
                            BorderRadius.circular(CreatorSpacing.pillRadius),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (z - currentZoom).abs() < 0.15
                                ? CreatorColors.accent
                                : CreatorColors.surface,
                            borderRadius: BorderRadius.circular(
                              CreatorSpacing.pillRadius,
                            ),
                            border: Border.all(
                              color: (z - currentZoom).abs() < 0.15
                                  ? CreatorColors.accentActive
                                  : CreatorColors.border,
                            ),
                          ),
                          child: Text(
                            z == 1.0
                                ? '1x'
                                : (z < 1.0 ? '0.5x' : '${z.round()}x'),
                            style: CreatorTypography.mono(
                              size: 12,
                              color: CreatorColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
                ),
              ),
            ),
          // Exact 5-item order: Flash, Zoom, Record, Settings, Flip Camera
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1. Flash toggle
              Tooltip(
                message: hasFlash
                    ? 'Turn light on or off'
                    : 'No flash on this camera',
                child: CreatorCircleIconButton(
                  icon: torchEnabled
                      ? Icons.flash_on_rounded
                      : Icons.flash_off_rounded,
                  label: 'Flash',
                  isActive: torchEnabled && hasFlash,
                  onPressed: hasFlash ? onToggleFlash : null,
                ),
              ),
              // 2. Zoom selector button
              Semantics(
                button: true,
                label: 'Zoom In / Out',
                child: InkWell(
                  onTap: () => onSelectZoom(nextZoom),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: CreatorSpacing.minTouchTarget,
                    height: CreatorSpacing.minTouchTarget,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: CreatorColors.elevated,
                      shape: BoxShape.circle,
                      border: Border.all(color: CreatorColors.border),
                    ),
                    child: Text(
                      currentZoom < 0.9
                          ? '0.5x'
                          : '${currentZoom.toStringAsFixed(currentZoom == currentZoom.roundToDouble() ? 0 : 1)}x',
                      style: CreatorTypography.mono(
                        size: 12,
                        color: CreatorColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              // 3. Large red recording button (+ pause if active & supported)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CreatorRecordButton(
                    state: recordState,
                    enabled: canRecord,
                    onPressed: onRecordTap,
                    tooltip: recordingBusy
                        ? 'Stop & save recording'
                        : 'Start recording',
                  ),
                  if (canPauseResume) ...[
                    const SizedBox(width: CreatorSpacing.s4),
                    CreatorCircleIconButton(
                      icon: isPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      label: isPaused ? 'Resume Recording' : 'Pause Recording',
                      isActive: isPaused,
                      onPressed: onPauseResumeTap,
                    ),
                  ],
                ],
              ),
              // 4. Settings button
              CreatorCircleIconButton(
                icon: Icons.settings_outlined,
                label: 'Settings',
                onPressed: recordingBusy ? null : onOpenSettings,
              ),
              // 5. Front/rear camera switch
              CreatorCircleIconButton(
                icon: Icons.cameraswitch_outlined,
                label: 'Flip Camera',
                onPressed: recordingBusy ? null : onFlipCamera,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AudioLevelMeterPill extends StatelessWidget {
  const _AudioLevelMeterPill({required this.audioLevelDb});

  final double audioLevelDb;

  @override
  Widget build(BuildContext context) {
    final normalizedLevel = ((audioLevelDb + 60.0) / 60.0).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: CreatorSpacing.s8,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: CreatorColors.background.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(CreatorSpacing.pillRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.mic_none_rounded,
            size: 14,
            color: CreatorColors.textPrimary,
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 44,
            height: 5,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: normalizedLevel,
                backgroundColor: CreatorColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(
                  normalizedLevel > 0.85
                      ? CreatorColors.recordRed
                      : CreatorColors.successGreen,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorLookRecordingBanner extends StatelessWidget {
  const _ColorLookRecordingBanner({
    required this.lookLabel,
    required this.strengthPercent,
    required this.bakeIntoRecording,
    required this.isRecordingActive,
    required this.onOpenFilters,
    required this.onEnableBake,
  });

  final String lookLabel;
  final int strengthPercent;
  final bool bakeIntoRecording;
  final bool isRecordingActive;
  final VoidCallback onOpenFilters;
  final VoidCallback onEnableBake;

  @override
  Widget build(BuildContext context) {
    final borderColor = bakeIntoRecording
        ? CreatorColors.accent.withValues(alpha: 0.7)
        : CreatorColors.warningAmber;
    final bgColor = bakeIntoRecording
        ? CreatorColors.accent.withValues(alpha: 0.14)
        : CreatorColors.warningAmber.withValues(alpha: 0.14);
    final fgColor = bakeIntoRecording
        ? CreatorColors.textPrimary
        : CreatorColors.warningAmber;

    final message = bakeIntoRecording
        ? (isRecordingActive
            ? 'Recording with look: $lookLabel ($strengthPercent%)'
            : 'Look "$lookLabel" ($strengthPercent%) • Applied to Recording')
        : 'Look "$lookLabel" is preview-only — video records ungraded';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CreatorSpacing.s12,
        0,
        CreatorSpacing.s12,
        CreatorSpacing.s4,
      ),
      child: InkWell(
        onTap: isRecordingActive ? null : onOpenFilters,
        borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: CreatorSpacing.s12,
            vertical: 4,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(
                bakeIntoRecording
                    ? Icons.palette_outlined
                    : Icons.warning_amber_rounded,
                size: 16,
                color: bakeIntoRecording
                    ? CreatorColors.accentActive
                    : CreatorColors.warningAmber,
              ),
              const SizedBox(width: CreatorSpacing.s8),
              Expanded(
                child: Text(
                  message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CreatorTypography.caption.copyWith(color: fgColor),
                ),
              ),
              if (!bakeIntoRecording && !isRecordingActive)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                  ),
                  onPressed: onEnableBake,
                  child: const Text('Apply to Video'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertStrip extends StatelessWidget {
  const _AlertStrip({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        CreatorSpacing.s12,
        0,
        CreatorSpacing.s12,
        CreatorSpacing.s4,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: CreatorSpacing.s12,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: CreatorColors.warningAmber.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(CreatorSpacing.cardRadius),
          border: Border.all(color: CreatorColors.warningAmber),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: CreatorColors.warningAmber),
            const SizedBox(width: CreatorSpacing.s8),
            Expanded(
              child: Text(
                message,
                style: CreatorTypography.caption.copyWith(
                  color: CreatorColors.warningAmber,
                ),
              ),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
          ],
        ),
      ),
    );
  }
}

class _ToolLinkTile extends StatelessWidget {
  const _ToolLinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: CreatorSpacing.minTouchTarget,
      leading: Icon(icon, color: CreatorColors.accent),
      title: Text(title, style: CreatorTypography.body),
      subtitle: Text(subtitle, style: CreatorTypography.caption),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: CreatorColors.textSecondary,
      ),
      onTap: onTap,
    );
  }
}
