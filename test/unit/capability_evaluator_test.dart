import 'package:creatorlens/core/design_system/design_system.dart';
import 'package:creatorlens/data/db/app_database.dart';
import 'package:creatorlens/data/repositories/capability_cache_repository.dart';
import 'package:creatorlens/platform/camera_api.g.dart';
import 'package:creatorlens/platform/capability_models.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

DeviceCapabilities _sampleCaps({
  List<CameraLensInfo>? lenses,
  List<VideoEncoderCapability>? encoders,
  bool dryRun = false,
  DualRecordingTier tier = DualRecordingTier.tierA,
}) {
  return DeviceCapabilities(
    platform: 'android',
    deviceModel: 'Pixel Test',
    osVersion: 'Android 15 (API 35)',
    appVersion: '1.0.0',
    lenses: lenses ??
        [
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
            ],
            supportedFpsRanges: [FpsRangeDto(minFps: 30, maxFps: 60)],
            highSpeedFpsRanges: const [],
            supportsManualExposure: true,
            isoRange: RangeIntDto(min: 50, max: 3200),
            exposureTimeNsRange: RangeIntDto(min: 100000, max: 500000000),
            supportsManualFocus: true,
            minFocusDistanceDiopters: 10.0,
            supportsOis: true,
            supportsEis: true,
            supportsAppleLog: false,
            supportsHdr10Bit: false,
            zoomRange: RangeDoubleDto(min: 1.0, max: 8.0),
            hasFlash: true,
            evRange: RangeDoubleDto(min: -2.0, max: 2.0),
          ),
        ],
    videoEncoders: encoders ??
        [
          VideoEncoderCapability(
            codecName: 'c2.qti.hevc.encoder',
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
    probedDualTier: tier,
    dualTierVerifiedByDryRun: dryRun,
    dualTierReason: 'Test reason',
    probeNotes: const [],
    probedAtEpochMs: 1700000000000,
  );
}

void main() {
  group('CapabilityEvaluator', () {
    test('recommends Tier A when 4K camera + 4K HW encoder + >=2 instances exist', () {
      final caps = _sampleCaps();
      expect(
        CapabilityEvaluator.recommendTierFromProbe(caps),
        DualRecordingTier.tierA,
      );
    });

    test('recommends Tier B when 1080p camera + >=2 HW encoder instances exist', () {
      final caps = _sampleCaps(
        lenses: [
          CameraLensInfo(
            id: '0',
            facing: LensFacing.back,
            lensType: LensType.wide,
            hardwareLevel: HardwareLevel.limited,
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
            zoomRange: RangeDoubleDto(min: 1.0, max: 4.0),
            hasFlash: true,
          ),
        ],
      );
      expect(
        CapabilityEvaluator.recommendTierFromProbe(caps),
        DualRecordingTier.tierB,
      );
    });

    test('recommends Tier C when only 1 HW encoder instance exists', () {
      final caps = _sampleCaps(
        encoders: [
          VideoEncoderCapability(
            codecName: 'c2.mtk.avc.encoder',
            mimeType: 'video/avc',
            isHardwareAccelerated: true,
            maxWidth: 1920,
            maxHeight: 1080,
            maxFpsAt1080p: 30,
            maxFpsAt4k: 0,
            maxConcurrentInstances: 1,
          ),
        ],
      );
      expect(
        CapabilityEvaluator.recommendTierFromProbe(caps),
        DualRecordingTier.tierC,
      );
    });

    test('recommends Tier D when no lenses exist', () {
      final caps = _sampleCaps(lenses: const []);
      expect(
        CapabilityEvaluator.recommendTierFromProbe(caps),
        DualRecordingTier.tierD,
      );
    });

    test('buildReport marks dual tier unverified until dry run passes', () {
      final report = CapabilityEvaluator.buildReport(_sampleCaps(dryRun: false));
      expect(report.first.status, CapabilitySupportStatus.unverified);

      final verifiedReport =
          CapabilityEvaluator.buildReport(_sampleCaps(dryRun: true));
      expect(verifiedReport.first.status, CapabilitySupportStatus.supported);
    });
  });

  group('CapabilityCacheRepository', () {
    test('saves and loads probe keyed by deviceModel + osVersion + appVersion', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = CapabilityCacheRepository(db);

      final caps = _sampleCaps();
      await repo.saveProbe(caps);

      final loaded = await repo.loadForDevice(
        deviceModel: 'Pixel Test',
        osVersion: 'Android 15 (API 35)',
        appVersion: '1.0.0',
      );
      expect(loaded, isNotNull);
      expect(loaded!.verifiedDualTier, equals('tierA'));
      expect(loaded.dryRunPassed, isFalse);

      final miss = await repo.loadForDevice(
        deviceModel: 'Pixel Test',
        osVersion: 'Android 16 (API 36)',
        appVersion: '1.0.0',
      );
      expect(miss, isNull);
    });
  });
}
