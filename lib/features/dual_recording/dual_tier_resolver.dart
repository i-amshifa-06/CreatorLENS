import '../../platform/camera_api.g.dart';

class DualOutputPlan {
  const DualOutputPlan({
    required this.activeTier,
    required this.outputMode,
    required this.primaryWidth,
    required this.primaryHeight,
    required this.secondaryWidth,
    required this.secondaryHeight,
    required this.isSecondaryUpscaled,
    required this.requiresPostExport,
    required this.effectivePortraitLabel,
    required this.tierExplanation,
  });

  final DualRecordingTier activeTier;
  final RecordingOutputMode outputMode;
  final int primaryWidth;
  final int primaryHeight;
  final int secondaryWidth;
  final int secondaryHeight;
  final bool isSecondaryUpscaled;
  final bool requiresPostExport;
  final String effectivePortraitLabel;
  final String tierExplanation;
}

/// Computes output dimensions and Tier A–D behavior strictly from verified
/// device tier and user tier downgrade preferences.
abstract final class DualTierResolver {
  static const List<DualRecordingTier> orderedTiers = [
    DualRecordingTier.tierA,
    DualRecordingTier.tierB,
    DualRecordingTier.tierC,
    DualRecordingTier.tierD,
  ];

  static bool isTierAllowed({
    required DualRecordingTier maxVerifiedTier,
    required DualRecordingTier requestedTier,
  }) {
    final maxIdx = orderedTiers.indexOf(maxVerifiedTier);
    final reqIdx = orderedTiers.indexOf(requestedTier);
    if (maxIdx < 0 || reqIdx < 0) return requestedTier == DualRecordingTier.tierD;
    // Lower index == higher capability (tierA=0, tierB=1, tierC=2, tierD=3).
    return reqIdx >= maxIdx;
  }

  static DualOutputPlan resolvePlan({
    required DualRecordingTier effectiveTier,
    required RecordingOutputMode outputMode,
    required int selectedWidth,
    required int selectedHeight,
    required bool upscaleTierBPortrait,
    required double customAspectRatio,
  }) {
    if (outputMode == RecordingOutputMode.landscapeOnly) {
      return DualOutputPlan(
        activeTier: effectiveTier,
        outputMode: outputMode,
        primaryWidth: selectedWidth,
        primaryHeight: selectedHeight,
        secondaryWidth: 0,
        secondaryHeight: 0,
        isSecondaryUpscaled: false,
        requiresPostExport: false,
        effectivePortraitLabel: 'YouTube Format (${selectedWidth}x$selectedHeight)',
        tierExplanation: 'Recording single YouTube Format (16:9) video.',
      );
    }

    if (outputMode == RecordingOutputMode.portraitOnly) {
      final (pw, ph) = _portraitSizeForMaster(
        masterHeight: selectedHeight,
        upscale: upscaleTierBPortrait,
      );
      return DualOutputPlan(
        activeTier: effectiveTier,
        outputMode: outputMode,
        primaryWidth: pw,
        primaryHeight: ph,
        secondaryWidth: 0,
        secondaryHeight: 0,
        isSecondaryUpscaled: selectedHeight < 1920 && upscaleTierBPortrait,
        requiresPostExport: false,
        effectivePortraitLabel: 'Reels & Shorts Format (${pw}x$ph)',
        tierExplanation: 'Recording single Reels & Shorts (9:16) video.',
      );
    }

    if (outputMode == RecordingOutputMode.square) {
      final sq = selectedHeight >= 2160 ? 2160 : 1080;
      return DualOutputPlan(
        activeTier: effectiveTier,
        outputMode: outputMode,
        primaryWidth: sq,
        primaryHeight: sq,
        secondaryWidth: 0,
        secondaryHeight: 0,
        isSecondaryUpscaled: false,
        requiresPostExport: false,
        effectivePortraitLabel: 'Square Format (${sq}x$sq)',
        tierExplanation: 'Recording single Square (1:1) video.',
      );
    }

    if (outputMode == RecordingOutputMode.customCrop) {
      final ar = customAspectRatio.clamp(0.4, 2.4);
      final h = selectedHeight >= 1080 ? 1080 : 720;
      final w = _even((h * ar).round());
      return DualOutputPlan(
        activeTier: effectiveTier,
        outputMode: outputMode,
        primaryWidth: w,
        primaryHeight: h,
        secondaryWidth: 0,
        secondaryHeight: 0,
        isSecondaryUpscaled: false,
        requiresPostExport: false,
        effectivePortraitLabel: 'Custom Frame (${w}x$h)',
        tierExplanation: 'Recording custom frame shape video.',
      );
    }

    // Dual mode (16:9 + 9:16) governed by Tier A-D:
    switch (effectiveTier) {
      case DualRecordingTier.tierA:
        return const DualOutputPlan(
          activeTier: DualRecordingTier.tierA,
          outputMode: RecordingOutputMode.dual,
          primaryWidth: 3840,
          primaryHeight: 2160,
          secondaryWidth: 1080,
          secondaryHeight: 1920,
          isSecondaryUpscaled: false,
          requiresPostExport: false,
          effectivePortraitLabel: 'Actual Reels & Shorts resolution: 1080x1920',
          tierExplanation:
              'Ultra HD (4K) YouTube + Full HD (1080x1920) Reels & Shorts recorded live together.',
        );
      case DualRecordingTier.tierB:
        final pw = upscaleTierBPortrait ? 1080 : 608;
        final ph = upscaleTierBPortrait ? 1920 : 1080;
        return DualOutputPlan(
          activeTier: DualRecordingTier.tierB,
          outputMode: RecordingOutputMode.dual,
          primaryWidth: 1920,
          primaryHeight: 1080,
          secondaryWidth: pw,
          secondaryHeight: ph,
          isSecondaryUpscaled: upscaleTierBPortrait,
          requiresPostExport: false,
          effectivePortraitLabel: upscaleTierBPortrait
              ? 'Actual Reels & Shorts resolution: 1080x1920 (Enlarged)'
              : 'Actual Reels & Shorts resolution: 608x1080',
          tierExplanation:
              'Full HD (1080p) YouTube + crisp 608x1080 Reels & Shorts recorded live together.',
        );
      case DualRecordingTier.tierC:
        final masterW = selectedWidth >= 3840 ? 3840 : 1920;
        final masterH = selectedHeight >= 2160 ? 2160 : 1080;
        final (pw, ph) = _portraitSizeForMaster(
          masterHeight: masterH,
          upscale: upscaleTierBPortrait,
        );
        return DualOutputPlan(
          activeTier: DualRecordingTier.tierC,
          outputMode: RecordingOutputMode.dual,
          primaryWidth: masterW,
          primaryHeight: masterH,
          secondaryWidth: pw,
          secondaryHeight: ph,
          isSecondaryUpscaled: masterH < 1920 && upscaleTierBPortrait,
          requiresPostExport: true,
          effectivePortraitLabel: 'Reels & Shorts created after stop: ${pw}x$ph',
          tierExplanation:
              'Saves YouTube video live, then creates Reels & Shorts video after stopping.',
        );
      case DualRecordingTier.tierD:
      case DualRecordingTier.unverified:
        return DualOutputPlan(
          activeTier: DualRecordingTier.tierD,
          outputMode: RecordingOutputMode.landscapeOnly,
          primaryWidth: selectedWidth,
          primaryHeight: selectedHeight,
          secondaryWidth: 0,
          secondaryHeight: 0,
          isSecondaryUpscaled: false,
          requiresPostExport: false,
          effectivePortraitLabel: 'Single format only (${selectedWidth}x$selectedHeight)',
          tierExplanation:
              'Your phone supports recording one format at a time.',
        );
    }
  }

  static (int, int) _portraitSizeForMaster({
    required int masterHeight,
    required bool upscale,
  }) {
    if (masterHeight >= 2160) return (1080, 1920);
    if (upscale) return (1080, 1920);
    return (608, 1080);
  }

  static int _even(int v) => (v % 2 == 0) ? v : v + 1;
}
