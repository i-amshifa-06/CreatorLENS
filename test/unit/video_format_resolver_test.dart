import 'package:creatorlens/features/pro_controls/video_format_resolver.dart';
import 'package:creatorlens/platform/camera_api.g.dart';
import 'package:flutter_test/flutter_test.dart';

CameraLensInfo _lens({
  required String id,
  List<SizeDto>? sizes,
  List<FpsRangeDto>? fpsRanges,
  List<FpsRangeDto>? highSpeedRanges,
}) {
  return CameraLensInfo(
    id: id,
    facing: id == '1' ? LensFacing.front : LensFacing.back,
    lensType: LensType.wide,
    hardwareLevel: HardwareLevel.full,
    isLogicalMultiCam: false,
    physicalCameraIds: const [],
    supportedVideoSizes: sizes ??
        [
          SizeDto(width: 3840, height: 2160),
          SizeDto(width: 1920, height: 1080),
          SizeDto(width: 1280, height: 720),
        ],
    supportedFpsRanges: fpsRanges ??
        [
          FpsRangeDto(minFps: 24, maxFps: 30),
          FpsRangeDto(minFps: 60, maxFps: 60),
        ],
    highSpeedFpsRanges: highSpeedRanges ?? const [],
    supportsManualExposure: true,
    supportsManualFocus: true,
    supportsOis: true,
    supportsEis: true,
    supportsAppleLog: false,
    supportsHdr10Bit: false,
    zoomRange: RangeDoubleDto(min: 1.0, max: 8.0),
    hasFlash: id != '1',
    evRange: RangeDoubleDto(min: -2.0, max: 2.0),
  );
}

List<VideoEncoderCapability> _encoders({bool includeHevc = true, int maxW = 3840}) {
  return [
    VideoEncoderCapability(
      codecName: 'c2.test.avc',
      mimeType: 'video/avc',
      isHardwareAccelerated: true,
      maxWidth: maxW,
      maxHeight: maxW == 3840 ? 2160 : 1080,
      maxFpsAt1080p: 60,
      maxFpsAt4k: 60,
      maxConcurrentInstances: 2,
    ),
    if (includeHevc)
      VideoEncoderCapability(
        codecName: 'c2.test.hevc',
        mimeType: 'video/hevc',
        isHardwareAccelerated: true,
        maxWidth: maxW,
        maxHeight: maxW == 3840 ? 2160 : 1080,
        maxFpsAt1080p: 60,
        maxFpsAt4k: 60,
        maxConcurrentInstances: 2,
      ),
  ];
}

void main() {
  group('VideoFormatResolver', () {
    test('disables unsupported codec and resolution with explicit reasons', () {
      final matrix = VideoFormatResolver.resolve(
        lens: _lens(
          id: '1',
          sizes: [SizeDto(width: 1920, height: 1080), SizeDto(width: 1280, height: 720)],
          fpsRanges: [FpsRangeDto(minFps: 30, maxFps: 30)],
        ),
        encoders: _encoders(includeHevc: false),
        selectedResolution: VideoResolutionOption.p1080,
        selectedCodec: VideoCodecType.h264,
      );

      final hevc = matrix.codecs.firstWhere((c) => c.value == VideoCodecType.hevc);
      expect(hevc.isSupported, isFalse);
      expect(hevc.unsupportedReason, isNotNull);

      final res4k = matrix.resolutions
          .firstWhere((r) => r.value == VideoResolutionOption.p4k);
      expect(res4k.isSupported, isFalse);
      expect(res4k.unsupportedReason, contains('3840x2160'));

      final fps60 = matrix.fpsOptions.firstWhere((f) => f.value == 60);
      expect(fps60.isSupported, isFalse);
    });

    test('includes high-speed fps options only when lens reports highSpeedFpsRanges', () {
      final matrix = VideoFormatResolver.resolve(
        lens: _lens(
          id: '0',
          highSpeedRanges: [FpsRangeDto(minFps: 120, maxFps: 120)],
        ),
        encoders: _encoders(),
        selectedResolution: VideoResolutionOption.p1080,
        selectedCodec: VideoCodecType.h264,
      );

      expect(matrix.fpsOptions.any((f) => f.value == 120 && f.isSupported), isTrue);
      expect(matrix.fpsOptions.any((f) => f.value == 240), isFalse);
    });

    test('clampSelection never silently downgrades and reports exact reason', () {
      final clamped = VideoFormatResolver.clampSelection(
        lens: _lens(
          id: '1',
          sizes: [SizeDto(width: 1920, height: 1080)],
          fpsRanges: [FpsRangeDto(minFps: 30, maxFps: 30)],
        ),
        encoders: _encoders(includeHevc: false),
        desiredResolution: VideoResolutionOption.p4k,
        desiredFps: 60,
        desiredCodec: VideoCodecType.hevc,
      );

      expect(clamped.resolution, VideoResolutionOption.p1080);
      expect(clamped.fps, 30);
      expect(clamped.codec, VideoCodecType.h264);
      expect(clamped.changeReason, contains('HEVC'));
      expect(clamped.changeReason, contains('4K'));
      expect(clamped.changeReason, contains('60 FPS'));
    });
  });
}
