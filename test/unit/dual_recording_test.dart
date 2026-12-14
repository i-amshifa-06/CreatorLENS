import 'package:creatorlens/core/utils/crop_math.dart';
import 'package:creatorlens/features/dual_recording/dual_tier_resolver.dart';
import 'package:creatorlens/platform/camera_api.g.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CropMath', () {
    test('computes centered 9:16 UV crop inside 16:9 master frame', () {
      final rect = CropMath.computeRect(
        centerX: 0.5,
        centerY: 0.5,
        zoom: 1.0,
        sourceAspectRatio: 16 / 9,
        targetAspectRatio: 9 / 16,
      );
      expect(rect.spanV, closeTo(1.0, 0.001));
      expect(rect.spanU, closeTo((9 / 16) / (16 / 9), 0.001));
      expect(rect.minU, greaterThan(0.3));
      expect(rect.maxU, lessThan(0.7));
    });

    test('clamps extreme pan so crop window never leaves master frame bounds', () {
      final rect = CropMath.computeRect(
        centerX: 0.0,
        centerY: 1.0,
        zoom: 1.0,
        sourceAspectRatio: 16 / 9,
        targetAspectRatio: 9 / 16,
      );
      expect(rect.minU, closeTo(0.0, 0.001));
      expect(rect.minV, closeTo(0.0, 0.001));
      expect(rect.maxU, lessThanOrEqualTo(1.0));
      expect(rect.maxV, closeTo(1.0, 0.001));
    });
  });

  group('DualTierResolver', () {
    test('allows selecting lower tiers but blocks higher unverified tiers', () {
      expect(
        DualTierResolver.isTierAllowed(
          maxVerifiedTier: DualRecordingTier.tierB,
          requestedTier: DualRecordingTier.tierA,
        ),
        isFalse,
      );
      expect(
        DualTierResolver.isTierAllowed(
          maxVerifiedTier: DualRecordingTier.tierB,
          requestedTier: DualRecordingTier.tierC,
        ),
        isTrue,
      );
    });

    test('Tier B defaults to native 608x1080 and labels upscale explicitly', () {
      final nativePlan = DualTierResolver.resolvePlan(
        effectiveTier: DualRecordingTier.tierB,
        outputMode: RecordingOutputMode.dual,
        selectedWidth: 1920,
        selectedHeight: 1080,
        upscaleTierBPortrait: false,
        customAspectRatio: 0.8,
      );
      expect(nativePlan.primaryWidth, 1920);
      expect(nativePlan.secondaryWidth, 608);
      expect(nativePlan.secondaryHeight, 1080);
      expect(nativePlan.isSecondaryUpscaled, isFalse);
      expect(nativePlan.effectivePortraitLabel, contains('608x1080'));

      final upscaledPlan = DualTierResolver.resolvePlan(
        effectiveTier: DualRecordingTier.tierB,
        outputMode: RecordingOutputMode.dual,
        selectedWidth: 1920,
        selectedHeight: 1080,
        upscaleTierBPortrait: true,
        customAspectRatio: 0.8,
      );
      expect(upscaledPlan.secondaryWidth, 1080);
      expect(upscaledPlan.secondaryHeight, 1920);
      expect(upscaledPlan.isSecondaryUpscaled, isTrue);
      expect(upscaledPlan.effectivePortraitLabel, contains('Enlarged'));
    });

    test('Tier C flags requiresPostExport for post-stop portrait generation', () {
      final plan = DualTierResolver.resolvePlan(
        effectiveTier: DualRecordingTier.tierC,
        outputMode: RecordingOutputMode.dual,
        selectedWidth: 1920,
        selectedHeight: 1080,
        upscaleTierBPortrait: false,
        customAspectRatio: 0.8,
      );
      expect(plan.requiresPostExport, isTrue);
      expect(plan.secondaryWidth, 608);
    });
  });
}
