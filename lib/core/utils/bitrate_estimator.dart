import '../../platform/camera_api.g.dart';

/// Bitrate and remaining storage time estimation utilities.
abstract final class BitrateEstimator {
  static const int defaultAudioBitrateBps = 192000;
  static const int minSafeFreeBytes = 150 * 1024 * 1024; // 150 MB safety reserve

  /// Recommends a default video bitrate (bps) based on output dimensions, fps, and codec.
  static int recommendedVideoBitrateBps({
    required int width,
    required int height,
    required int fps,
    required VideoCodecType codec,
  }) {
    final pixels = width * height;
    int baseH264Bps;
    if (pixels >= 3840 * 2160) {
      baseH264Bps = fps >= 50 ? 68000000 : 45000000;
    } else if (pixels >= 2560 * 1440) {
      baseH264Bps = fps >= 50 ? 32000000 : 22000000;
    } else if (pixels >= 1920 * 1080) {
      baseH264Bps = fps >= 50 ? 20000000 : 12000000;
    } else {
      baseH264Bps = fps >= 50 ? 10000000 : 6000000;
    }
    return codec == VideoCodecType.hevc
        ? (baseH264Bps * 0.72).round()
        : baseH264Bps;
  }

  /// Estimates remaining recording seconds after reserving [reserveBytes].
  static int estimateRemainingSeconds({
    required int availableBytes,
    required int totalBitrateBps,
    int reserveBytes = minSafeFreeBytes,
  }) {
    final usableBytes = availableBytes - reserveBytes;
    if (usableBytes <= 0 || totalBitrateBps <= 0) return 0;
    final bytesPerSecond = totalBitrateBps / 8.0;
    return (usableBytes / bytesPerSecond).floor();
  }

  static String formatBytesCompact(int bytes) {
    if (bytes <= 0) return '0 B';
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(1)} GB';
    }
    if (bytes >= mb) {
      return '${(bytes / mb).round()} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }
}
