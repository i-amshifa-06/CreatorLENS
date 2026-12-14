import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';
import '../../core/utils/timecode_formatter.dart';
import '../../platform/camera_api.g.dart';
import '../camera/overlays/guides_overlay.dart';
import '../dual_recording/dual_tier_resolver.dart';

/// Pro Controls panel driven by verified native DeviceCapabilities (Phases 4 & 5).
class ProControlsPanel extends ConsumerWidget {
  const ProControlsPanel({super.key});

  ManualControlsConfig _copyControls(
    ManualControlsConfig c, {
    double? zoomRatio,
    bool? autoFocus,
    double? focusDistanceNormalized,
    bool? afLock,
    bool? aeLock,
    double? evCompensation,
    bool? autoExposure,
    int? iso,
    int? shutterNs,
    WhiteBalancePreset? wbPreset,
    int? wbKelvin,
    StabilizationMode? stabilization,
    bool? torchEnabled,
    bool? mirrorFrontPreview,
    bool? focusPeakingEnabled,
    bool? zebrasEnabled,
    bool? histogramEnabled,
  }) {
    return ManualControlsConfig(
      zoomRatio: zoomRatio ?? c.zoomRatio,
      autoFocus: autoFocus ?? c.autoFocus,
      focusDistanceNormalized:
          focusDistanceNormalized ?? c.focusDistanceNormalized,
      afLock: afLock ?? c.afLock,
      aeLock: aeLock ?? c.aeLock,
      evCompensation: evCompensation ?? c.evCompensation,
      autoExposure: autoExposure ?? c.autoExposure,
      iso: iso ?? c.iso,
      shutterNs: shutterNs ?? c.shutterNs,
      wbPreset: wbPreset ?? c.wbPreset,
      wbKelvin: wbKelvin ?? c.wbKelvin,
      stabilization: stabilization ?? c.stabilization,
      torchEnabled: torchEnabled ?? c.torchEnabled,
      mirrorFrontPreview: mirrorFrontPreview ?? c.mirrorFrontPreview,
      focusPeakingEnabled: focusPeakingEnabled ?? c.focusPeakingEnabled,
      zebrasEnabled: zebrasEnabled ?? c.zebrasEnabled,
      zebraThreshold: c.zebraThreshold,
      histogramEnabled: histogramEnabled ?? c.histogramEnabled,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uiState = ref.watch(cameraSkeletonUiProvider);
    final engine = ref.watch(cameraEngineProvider);
    final notifier = ref.read(cameraEngineProvider.notifier);
    final matrix = engine.verifiedFormats;
    final lens = engine.activeLens;
    final controls = engine.manualControls;
    final locked = engine.isRecordingActive;
    final plan = DualTierResolver.resolvePlan(
      effectiveTier: engine.activeDualTier,
      outputMode: uiState.mode.outputMode,
      selectedWidth: engine.selectedResolution.width,
      selectedHeight: engine.selectedResolution.height,
      upscaleTierBPortrait: engine.upscaleTierBPortrait,
      customAspectRatio: engine.customAspectRatio,
    );
    final mbPerMin =
        (engine.totalBitrateForMode(uiState.mode) / 8.0 * 60.0) / (1024 * 1024);

    if (matrix == null || lens == null) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SkeletonStatusBanner(
            message:
                'Checking what cameras and video options your phone supports...',
          ),
        ],
      );
    }

    final facingLenses = engine.lensesForCurrentFacing;
    final minZoom = lens.zoomRange.min;
    final maxZoom = lens.zoomRange.max.clamp(minZoom, 12.0);
    final evMin = lens.evRange?.min ?? -2.0;
    final evMax = lens.evRange?.max ?? 2.0;
    final isoMin = (lens.isoRange?.min ?? 50).toDouble();
    final isoMax = (lens.isoRange?.max ?? 3200).toDouble();
    final shutterMinNs = (lens.exposureTimeNsRange?.min ?? 250000).toDouble();
    final shutterMaxNs =
        (lens.exposureTimeNsRange?.max ?? 100000000).toDouble();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (engine.formatNotice != null) ...[
          SkeletonStatusBanner(message: engine.formatNotice!),
          const SizedBox(height: CreatorSpacing.s12),
        ],
        const Text('Record Both Formats & Frame Position',
            style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s8),
        Text(
          '${plan.effectivePortraitLabel} • ${plan.tierExplanation}',
          style: CreatorTypography.caption,
        ),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: DualTierResolver.orderedTiers.map((tier) {
            final allowed = DualTierResolver.isTierAllowed(
              maxVerifiedTier: engine.maxVerifiedDualTier,
              requestedTier: tier,
            );
            final label = switch (tier) {
              DualRecordingTier.tierA => 'Best (4K + 1080p)',
              DualRecordingTier.tierB => 'Standard (1080p)',
              DualRecordingTier.tierC => 'After Shoot (Post)',
              DualRecordingTier.tierD => 'Single Format Only',
              DualRecordingTier.unverified => 'Not Checked',
            };
            return CreatorChip(
              label: label,
              selected: engine.activeDualTier == tier,
              enabled: allowed && !locked,
              disabledReason: locked
                  ? 'Locked while recording'
                  : 'Higher than your phone supports',
              onTap: () => notifier.setDualTierOverride(tier),
            );
          }).toList(),
        ),
        const SizedBox(height: CreatorSpacing.s8),
        OutlinedButton.icon(
          onPressed: (engine.isRunningDryRun || locked)
              ? null
              : () => notifier.runDualDryRun(),
          icon: Icon(
            engine.isRunningDryRun
                ? Icons.hourglass_top_rounded
                : Icons.verified_outlined,
          ),
          label: Text(
            engine.isRunningDryRun
                ? 'Checking Both Formats...'
                : (engine.isDualVerified
                    ? 'Re-run Camera Compatibility Check'
                    : 'Run Camera Compatibility Check'),
          ),
        ),
        if (engine.activeDualTier == DualRecordingTier.tierB)
          CreatorToggleRow(
            title: 'Upscale Reels & Shorts to 1080×1920',
            subtitle:
                'Off by default (keeps crisp native 608×1080 framing without upscaling)',
            value: engine.upscaleTierBPortrait,
            enabled: !locked,
            onChanged: notifier.setUpscaleTierBPortrait,
          ),
        CreatorProSlider(
          label: 'Adjust Video Frame Zoom',
          valueLabel: '${engine.cropZoom.toStringAsFixed(2)}x',
          value: engine.cropZoom,
          min: 1.0,
          max: 2.5,
          onChanged: (z) => notifier.updateLiveCrop(zoom: z, mode: uiState.mode),
        ),
        if (uiState.mode == CaptureMode.custom)
          CreatorProSlider(
            label: 'Custom Frame Shape',
            valueLabel: '${engine.customAspectRatio.toStringAsFixed(2)}:1',
            value: engine.customAspectRatio,
            min: 0.5,
            max: 2.0,
            enabled: !locked,
            onChanged: notifier.setCustomAspectRatio,
          ),
        const Divider(height: CreatorSpacing.s24),
        if (facingLenses.length > 1) ...[
          const Text('Camera Lens', style: CreatorTypography.caption),
          const SizedBox(height: CreatorSpacing.s8),
          Wrap(
            spacing: CreatorSpacing.s8,
            runSpacing: CreatorSpacing.s8,
            children: facingLenses.map((l) {
              final label = switch (l.lensType) {
                LensType.ultraWide => 'Ultra-Wide',
                LensType.wide => 'Main Wide',
                LensType.telephoto => 'Zoom (Tele)',
                LensType.unknown => 'Camera ${l.id}',
              };
              return CreatorChip(
                label: label,
                selected: l.id == lens.id,
                enabled: !locked,
                disabledReason: 'Locked while recording',
                onTap: () => notifier.selectCamera(l.id),
              );
            }).toList(),
          ),
          const SizedBox(height: CreatorSpacing.s16),
        ],
        CreatorProSlider(
          label: 'Zoom In / Out',
          valueLabel: '${controls.zoomRatio.toStringAsFixed(1)}x',
          value: controls.zoomRatio,
          min: minZoom,
          max: maxZoom > minZoom ? maxZoom : minZoom + 0.1,
          enabled: maxZoom > minZoom,
          disabledReason: 'Fixed zoom on this camera',
          onChanged: (v) => notifier.updateManualControls(
            (c) => _copyControls(c, zoomRatio: v),
          ),
        ),
        const Divider(height: CreatorSpacing.s24),
        const Text('Video Resolution', style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: matrix.resolutions.map((opt) {
            return CreatorChip(
              label: opt.label,
              selected: engine.selectedResolution == opt.value,
              enabled: opt.isSupported && !locked,
              disabledReason: locked
                  ? 'Locked while recording'
                  : opt.unsupportedReason,
              onTap: () => notifier.setResolution(opt.value),
            );
          }).toList(),
        ),
        const SizedBox(height: CreatorSpacing.s16),
        const Text('Video Smoothness', style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s4),
        const Text(
          'Higher frame rates make movement look smoother.',
          style: CreatorTypography.caption,
        ),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: matrix.fpsOptions.map((opt) {
            return CreatorChip(
              label: opt.label,
              selected: engine.selectedFps == opt.value,
              enabled: opt.isSupported && !locked,
              disabledReason: locked
                  ? 'Locked while recording'
                  : opt.unsupportedReason,
              onTap: () => notifier.setFps(opt.value),
            );
          }).toList(),
        ),
        const SizedBox(height: CreatorSpacing.s16),
        const Text('Video Format', style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: matrix.codecs.map((opt) {
            return CreatorChip(
              label: opt.label,
              selected: engine.selectedCodec == opt.value,
              enabled: opt.isSupported && !locked,
              disabledReason: locked
                  ? 'Locked while recording'
                  : opt.unsupportedReason,
              onTap: () => notifier.setCodec(opt.value),
            );
          }).toList(),
        ),
        const SizedBox(height: CreatorSpacing.s12),
        CreatorToggleRow(
          title: 'Custom Video Quality Level',
          subtitle:
              'Choose how much detail your video keeps • Est. ${mbPerMin.toStringAsFixed(0)} MB/min'
              '${engine.storageStatus != null ? ' • ~${TimecodeFormatter.formatRemainingMinutes(engine.storageStatus!.estimatedRemainingSeconds)} left' : ''}',
          value: engine.customVideoBitrateBps != null,
          enabled: !locked,
          onChanged: (custom) {
            notifier.setCustomBitrateBps(
              custom ? engine.effectiveVideoBitrateBps : null,
            );
          },
        ),
        CreatorProSlider(
          label: engine.customVideoBitrateBps == null
              ? 'Video Quality Level (Auto)'
              : 'Video Quality Level (Custom)',
          valueLabel:
              '${(engine.effectiveVideoBitrateBps / 1000000).toStringAsFixed(0)} Mbps',
          value: (engine.effectiveVideoBitrateBps / 1000000).clamp(4.0, 100.0),
          min: 4.0,
          max: 100.0,
          enabled: engine.customVideoBitrateBps != null && !locked,
          disabledReason: locked
              ? 'Locked while recording'
              : 'Turn on Custom Video Quality Level above to adjust',
          onChanged: (mbps) =>
              notifier.setCustomBitrateBps((mbps.round() * 1000000)),
        ),
        const Divider(height: CreatorSpacing.s24),
        CreatorToggleRow(
          title: 'Manual Focus Control',
          subtitle: lens.supportsManualFocus
              ? 'Turn on to drag focus from far away to close-up'
              : 'Fixed focus on this camera',
          value: !controls.autoFocus,
          enabled: lens.supportsManualFocus,
          onChanged: (mf) => notifier.updateManualControls(
            (c) => _copyControls(c, autoFocus: !mf),
          ),
        ),
        CreatorProSlider(
          label: 'Focus Distance',
          valueLabel: controls.autoFocus
              ? 'Auto Focus'
              : '${(controls.focusDistanceNormalized * 100).round()}%',
          value: controls.focusDistanceNormalized,
          min: 0.0,
          max: 1.0,
          enabled: !controls.autoFocus && lens.supportsManualFocus,
          disabledReason: 'Turn on Manual Focus Control above to adjust',
          onChanged: (v) => notifier.updateManualControls(
            (c) => _copyControls(c, focusDistanceNormalized: v),
          ),
        ),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: [
            CreatorChip(
              label: 'Lock Focus',
              selected: controls.afLock,
              enabled: controls.autoFocus,
              disabledReason: 'Manual focus is on',
              onTap: () => notifier.updateManualControls(
                (c) => _copyControls(c, afLock: !c.afLock),
              ),
            ),
            CreatorChip(
              label: 'Lock Brightness',
              selected: controls.aeLock,
              enabled: controls.autoExposure,
              disabledReason: 'Manual light & motion is on',
              onTap: () => notifier.updateManualControls(
                (c) => _copyControls(c, aeLock: !c.aeLock),
              ),
            ),
          ],
        ),
        const SizedBox(height: CreatorSpacing.s12),
        CreatorToggleRow(
          title: 'Manual Light & Motion',
          subtitle: lens.supportsManualExposure
              ? 'Manually control Light Sensitivity (ISO) and Motion & Light'
              : 'Manual light control is not supported on this camera',
          value: !controls.autoExposure,
          enabled: lens.supportsManualExposure,
          onChanged: (manual) => notifier.updateManualControls(
            (c) => _copyControls(c, autoExposure: !manual),
          ),
        ),
        if (controls.autoExposure)
          CreatorProSlider(
            label: 'Brightness Adjustment',
            valueLabel:
                '${controls.evCompensation >= 0 ? '+' : ''}${controls.evCompensation.toStringAsFixed(1)} EV',
            value: controls.evCompensation,
            min: evMin,
            max: evMax > evMin ? evMax : evMin + 0.5,
            onChanged: (v) => notifier.updateManualControls(
              (c) => _copyControls(c, evCompensation: v),
            ),
          )
        else ...[
          CreatorProSlider(
            label: 'Light Sensitivity (ISO)',
            valueLabel: '${controls.iso}',
            value: controls.iso.toDouble(),
            min: isoMin,
            max: isoMax > isoMin ? isoMax : isoMin + 50,
            onChanged: (v) => notifier.updateManualControls(
              (c) => _copyControls(c, iso: v.round()),
            ),
          ),
          const Text(
            'Controls how sensitive your camera is to light.',
            style: CreatorTypography.caption,
          ),
          const SizedBox(height: CreatorSpacing.s4),
          CreatorProSlider(
            label: 'Motion & Light (Shutter)',
            valueLabel: '1/${(1000000000 / controls.shutterNs).round()}s',
            value: controls.shutterNs.toDouble(),
            min: shutterMinNs,
            max: shutterMaxNs > shutterMinNs ? shutterMaxNs : shutterMinNs + 1000,
            onChanged: (v) => notifier.updateManualControls(
              (c) => _copyControls(c, shutterNs: v.round()),
            ),
          ),
          const Text(
            'Controls how movement and light appear in your video.',
            style: CreatorTypography.caption,
          ),
        ],
        const Divider(height: CreatorSpacing.s24),
        const Text('Color Temperature', style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s4),
        const Text(
          'Make your video look warmer or cooler.',
          style: CreatorTypography.caption,
        ),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: WhiteBalancePreset.values.map((preset) {
            final presetLabel = switch (preset) {
              WhiteBalancePreset.auto => 'Auto',
              WhiteBalancePreset.daylight => 'Daylight',
              WhiteBalancePreset.cloudy => 'Cloudy',
              WhiteBalancePreset.tungsten => 'Warm Bulb',
              WhiteBalancePreset.fluorescent => 'Cool Light',
              WhiteBalancePreset.kelvin => 'Custom (K)',
            };
            return CreatorChip(
              label: presetLabel,
              selected: controls.wbPreset == preset,
              onTap: () => notifier.updateManualControls(
                (c) => _copyControls(c, wbPreset: preset),
              ),
            );
          }).toList(),
        ),
        if (controls.wbPreset == WhiteBalancePreset.kelvin)
          CreatorProSlider(
            label: 'Warmth (Kelvin)',
            valueLabel: '${controls.wbKelvin}K',
            value: controls.wbKelvin.toDouble(),
            min: 2500,
            max: 8000,
            onChanged: (v) => notifier.updateManualControls(
              (c) => _copyControls(c, wbKelvin: v.round()),
            ),
          ),
        const SizedBox(height: CreatorSpacing.s16),
        const Text('Reduce Camera Shake', style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: [
            CreatorChip(
              label: 'Off',
              selected: controls.stabilization == StabilizationMode.off,
              onTap: () => notifier.updateManualControls(
                (c) => _copyControls(c, stabilization: StabilizationMode.off),
              ),
            ),
            CreatorChip(
              label: 'Electronic Stabilization',
              selected: controls.stabilization == StabilizationMode.eis,
              enabled: lens.supportsEis,
              disabledReason: 'Electronic stabilization not supported on this camera',
              onTap: () => notifier.updateManualControls(
                (c) => _copyControls(c, stabilization: StabilizationMode.eis),
              ),
            ),
            CreatorChip(
              label: 'Optical Stabilization',
              selected: controls.stabilization == StabilizationMode.ois,
              enabled: lens.supportsOis,
              disabledReason: 'Optical stabilization not present on this camera',
              onTap: () => notifier.updateManualControls(
                (c) => _copyControls(c, stabilization: StabilizationMode.ois),
              ),
            ),
          ],
        ),
        const Divider(height: CreatorSpacing.s24),
        const Text('Composition & Viewfinder Helpers (Preview Only)',
            style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: CompositionGridType.values.map((grid) {
            return CreatorChip(
              label: grid.label,
              selected: engine.gridType == grid,
              onTap: () => notifier.setGridType(grid),
            );
          }).toList(),
        ),
        const SizedBox(height: CreatorSpacing.s8),
        CreatorToggleRow(
          title: 'Continuous Light',
          subtitle: lens.hasFlash
              ? 'Keep the camera light on while filming'
              : 'No flash light on this camera',
          value: controls.torchEnabled,
          enabled: lens.hasFlash,
          onChanged: (v) => notifier.updateManualControls(
            (c) => _copyControls(c, torchEnabled: v),
          ),
        ),
        if (lens.facing == LensFacing.front)
          CreatorToggleRow(
            title: 'Mirror Selfie Preview',
            subtitle: 'Flips your preview only; saved videos stay normal',
            value: controls.mirrorFrontPreview,
            onChanged: (v) => notifier.updateManualControls(
              (c) => _copyControls(c, mirrorFrontPreview: v),
            ),
          ),
        CreatorToggleRow(
          title: 'Straight Horizon Guide',
          value: engine.showLevelIndicator,
          onChanged: (_) => notifier.toggleLevelIndicator(),
        ),
        CreatorToggleRow(
          title: 'Light & Exposure Guide',
          subtitle: 'Shows live light balance graph on screen only',
          value: controls.histogramEnabled,
          onChanged: (v) => notifier.updateManualControls(
            (c) => _copyControls(c, histogramEnabled: v),
          ),
        ),
        CreatorToggleRow(
          title: 'Focus Highlight',
          subtitle: 'Shows colored edges around sharp areas on screen only',
          value: controls.focusPeakingEnabled,
          onChanged: (v) => notifier.updateManualControls(
            (c) => _copyControls(c, focusPeakingEnabled: v),
          ),
        ),
        CreatorToggleRow(
          title: 'Overexposure Warning',
          subtitle: 'Shows stripes over overly bright areas on screen only',
          value: controls.zebrasEnabled,
          onChanged: (v) => notifier.updateManualControls(
            (c) => _copyControls(c, zebrasEnabled: v),
          ),
        ),
        const Divider(height: CreatorSpacing.s24),
        const Text('Social Framing Guides & Recording Timer',
            style: CreatorTypography.caption),
        const SizedBox(height: CreatorSpacing.s8),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: SafeAreaGuideType.values.map((guide) {
            return CreatorChip(
              label: guide.label,
              selected: engine.safeAreaGuide == guide,
              onTap: () => notifier.setSafeAreaGuide(guide),
            );
          }).toList(),
        ),
        const SizedBox(height: CreatorSpacing.s12),
        Wrap(
          spacing: CreatorSpacing.s8,
          runSpacing: CreatorSpacing.s8,
          children: [0, 3, 5, 10].map((sec) {
            return CreatorChip(
              label: sec == 0 ? 'Timer Off' : 'Timer ${sec}s',
              selected: engine.countdownSeconds == sec,
              onTap: () => notifier.setCountdownSeconds(sec),
            );
          }).toList(),
        ),
        const SizedBox(height: CreatorSpacing.s8),
        CreatorToggleRow(
          title: 'Remote Shutter (Volume / Bluetooth)',
          subtitle: 'Start or stop recording using volume buttons or Bluetooth remote',
          value: engine.remoteShutterEnabled,
          onChanged: notifier.setRemoteShutterEnabled,
        ),
      ],
    );
  }
}
