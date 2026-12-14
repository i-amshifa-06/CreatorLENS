import '../../platform/camera_api.g.dart';

enum VideoResolutionOption {
  p720('HD (720p)', 1280, 720),
  p1080('Full HD (1080p)', 1920, 1080),
  p2k('Quad HD (2K)', 2560, 1440),
  p4k('Ultra HD (4K)', 3840, 2160);

  const VideoResolutionOption(this.label, this.width, this.height);
  final String label;
  final int width;
  final int height;
}

class ResolvedOption<T> {
  const ResolvedOption({
    required this.value,
    required this.label,
    required this.isSupported,
    this.unsupportedReason,
  });

  final T value;
  final String label;
  final bool isSupported;
  final String? unsupportedReason;
}

class VerifiedFormatMatrix {
  const VerifiedFormatMatrix({
    required this.resolutions,
    required this.fpsOptions,
    required this.codecs,
  });

  final List<ResolvedOption<VideoResolutionOption>> resolutions;
  final List<ResolvedOption<int>> fpsOptions;
  final List<ResolvedOption<VideoCodecType>> codecs;
}

class ClampedFormatSelection {
  const ClampedFormatSelection({
    required this.resolution,
    required this.fps,
    required this.codec,
    this.changeReason,
  });

  final VideoResolutionOption resolution;
  final int fps;
  final VideoCodecType codec;
  final String? changeReason;
}

/// Derives selectable video resolutions, FPS options, and codecs strictly
/// from native CameraLensInfo + VideoEncoderCapability probe results.
abstract final class VideoFormatResolver {
  static const List<int> standardFpsCandidates = [24, 25, 30, 48, 50, 60];
  static const List<int> highSpeedFpsCandidates = [120, 240];

  static VerifiedFormatMatrix resolve({
    required CameraLensInfo lens,
    required List<VideoEncoderCapability> encoders,
    required VideoResolutionOption selectedResolution,
    required VideoCodecType selectedCodec,
  }) {
    final codecOptions = VideoCodecType.values.map((codec) {
      final mime = codec == VideoCodecType.hevc ? 'video/hevc' : 'video/avc';
      final matching = encoders.where((e) => e.mimeType == mime).toList();
      final hw = matching.any((e) => e.isHardwareAccelerated);
      final any = matching.isNotEmpty;
      final label = codec == VideoCodecType.hevc
          ? 'High-Efficiency Video (HEVC)'
          : 'Standard Video (H.264)';
      if (hw) {
        return ResolvedOption(value: codec, label: label, isSupported: true);
      }
      return ResolvedOption(
        value: codec,
        label: label,
        isSupported: false,
        unsupportedReason: any
            ? '$label requires hardware support that this phone lacks.'
            : '$label is not supported by this phone.',
      );
    }).toList();

    final hwEncoders =
        encoders.where((e) => e.isHardwareAccelerated).toList();
    final activeCodecMime =
        selectedCodec == VideoCodecType.hevc ? 'video/hevc' : 'video/avc';
    final codecEncoders =
        hwEncoders.where((e) => e.mimeType == activeCodecMime).toList();
    final encodersToCheck =
        codecEncoders.isNotEmpty ? codecEncoders : hwEncoders;

    final resolutionOptions = VideoResolutionOption.values.map((res) {
      final lensSupports = lens.supportedVideoSizes.any(
        (s) => s.width >= res.width && s.height >= res.height,
      );
      final encSupports = encodersToCheck.any(
        (e) => e.maxWidth >= res.width && e.maxHeight >= res.height,
      );
      if (lensSupports && encSupports) {
        return ResolvedOption(
          value: res,
          label: res.label,
          isSupported: true,
        );
      }
      final reason = !lensSupports
          ? 'This camera lens does not support ${res.width}x${res.height} video.'
          : 'This phone does not support ${res.width}x${res.height} in ${selectedCodec == VideoCodecType.hevc ? 'HEVC' : 'Standard Video (H.264)'}.';
      return ResolvedOption(
        value: res,
        label: res.label,
        isSupported: false,
        unsupportedReason: reason,
      );
    }).toList();

    final fpsList = <ResolvedOption<int>>[];
    for (final fps in standardFpsCandidates) {
      final lensSupports = lens.supportedFpsRanges.any(
        (r) => r.minFps <= fps && r.maxFps >= fps,
      );
      final encSupports = encodersToCheck.any((e) {
        if (selectedResolution == VideoResolutionOption.p4k) {
          return e.maxFpsAt4k == 0 || e.maxFpsAt4k >= fps;
        }
        return e.maxFpsAt1080p == 0 || e.maxFpsAt1080p >= fps;
      });
      final fpsLabel = switch (fps) {
        24 => 'Cinematic (24 FPS)',
        30 => 'Standard (30 FPS)',
        60 => 'Smooth (60 FPS)',
        _ => '$fps FPS',
      };
      if (lensSupports && encSupports) {
        fpsList.add(
          ResolvedOption(value: fps, label: fpsLabel, isSupported: true),
        );
      } else {
        fpsList.add(
          ResolvedOption(
            value: fps,
            label: fpsLabel,
            isSupported: false,
            unsupportedReason: !lensSupports
                ? 'This camera lens does not support $fps FPS.'
                : 'Your phone cannot record $fps FPS at ${selectedResolution.label}.',
          ),
        );
      }
    }

    for (final fps in highSpeedFpsCandidates) {
      final supportedHighSpeed = lens.highSpeedFpsRanges.any(
        (r) => r.minFps <= fps && r.maxFps >= fps,
      );
      if (supportedHighSpeed) {
        fpsList.add(
          ResolvedOption(
            value: fps,
            label: 'Slow Motion ($fps FPS)',
            isSupported: true,
          ),
        );
      }
    }

    return VerifiedFormatMatrix(
      resolutions: resolutionOptions,
      fpsOptions: fpsList,
      codecs: codecOptions,
    );
  }

  /// Ensures the active selection is always valid for [lens] and [encoders].
  /// Never silently downgrades: reports the exact change in [changeReason].
  static ClampedFormatSelection clampSelection({
    required CameraLensInfo lens,
    required List<VideoEncoderCapability> encoders,
    required VideoResolutionOption desiredResolution,
    required int desiredFps,
    required VideoCodecType desiredCodec,
  }) {
    final reasons = <String>[];

    final initialMatrix = resolve(
      lens: lens,
      encoders: encoders,
      selectedResolution: desiredResolution,
      selectedCodec: desiredCodec,
    );

    var codec = desiredCodec;
    final codecSupported = initialMatrix.codecs
        .any((c) => c.value == desiredCodec && c.isSupported);
    if (!codecSupported) {
      final fallbackCodec = initialMatrix.codecs
          .where((c) => c.isSupported)
          .map((c) => c.value)
          .firstOrNull;
      if (fallbackCodec != null) {
        codec = fallbackCodec;
        reasons.add(
          '${desiredCodec == VideoCodecType.hevc ? 'High-Efficiency Video (HEVC)' : 'Standard Video (H.264)'} is unavailable; switched to ${codec == VideoCodecType.hevc ? 'HEVC' : 'Standard Video (H.264)'}',
        );
      }
    }

    var matrix = resolve(
      lens: lens,
      encoders: encoders,
      selectedResolution: desiredResolution,
      selectedCodec: codec,
    );

    var resolution = desiredResolution;
    final resSupported = matrix.resolutions
        .any((r) => r.value == desiredResolution && r.isSupported);
    if (!resSupported) {
      final fallbackRes = matrix.resolutions.reversed
          .where((r) => r.isSupported)
          .map((r) => r.value)
          .firstOrNull ??
          VideoResolutionOption.p720;
      resolution = fallbackRes;
      reasons.add(
        '${desiredResolution.label} is not supported on this camera; switched to ${resolution.label}',
      );
    }

    matrix = resolve(
      lens: lens,
      encoders: encoders,
      selectedResolution: resolution,
      selectedCodec: codec,
    );

    var fps = desiredFps;
    final fpsSupported =
        matrix.fpsOptions.any((f) => f.value == desiredFps && f.isSupported);
    if (!fpsSupported) {
      final fallbackFps = matrix.fpsOptions
              .where((f) => f.isSupported && f.value == 30)
              .map((f) => f.value)
              .firstOrNull ??
          matrix.fpsOptions
              .where((f) => f.isSupported)
              .map((f) => f.value)
              .lastOrNull ??
          30;
      fps = fallbackFps;
      reasons.add(
        '$desiredFps FPS is not supported at ${resolution.label}; switched to $fps FPS',
      );
    }

    return ClampedFormatSelection(
      resolution: resolution,
      fps: fps,
      codec: codec,
      changeReason: reasons.isEmpty ? null : reasons.join('. '),
    );
  }
}
