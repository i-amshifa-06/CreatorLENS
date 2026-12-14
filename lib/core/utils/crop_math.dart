import 'dart:convert';

class NormalizedCropRect {
  const NormalizedCropRect({
    required this.minU,
    required this.minV,
    required this.spanU,
    required this.spanV,
    required this.clampedCenterX,
    required this.clampedCenterY,
  });

  final double minU;
  final double minV;
  final double spanU;
  final double spanV;
  final double clampedCenterX;
  final double clampedCenterY;

  double get maxU => minU + spanU;
  double get maxV => minV + spanV;
}

class CropKeyframe {
  const CropKeyframe({
    required this.timestampMs,
    required this.centerX,
    required this.centerY,
    required this.zoom,
    required this.targetAspectRatio,
  });

  final int timestampMs;
  final double centerX;
  final double centerY;
  final double zoom;
  final double targetAspectRatio;

  Map<String, dynamic> toJson() => {
        'timestampMs': timestampMs,
        'centerX': centerX,
        'centerY': centerY,
        'zoom': zoom,
        'targetAspectRatio': targetAspectRatio,
      };
}

/// Pure crop window math matching native GL/Metal CropTransform shaders.
abstract final class CropMath {
  static NormalizedCropRect computeRect({
    required double centerX,
    required double centerY,
    required double zoom,
    required double sourceAspectRatio,
    required double targetAspectRatio,
  }) {
    final safeZoom = zoom.clamp(1.0, 4.0);
    final safeSource = sourceAspectRatio <= 0 ? (16 / 9) : sourceAspectRatio;
    final safeTarget = targetAspectRatio <= 0 ? (9 / 16) : targetAspectRatio;

    double spanU;
    double spanV;
    if (safeTarget <= safeSource) {
      spanV = 1.0 / safeZoom;
      spanU = (safeTarget / safeSource) / safeZoom;
    } else {
      spanU = 1.0 / safeZoom;
      spanV = (safeSource / safeTarget) / safeZoom;
    }

    spanU = spanU.clamp(0.05, 1.0);
    spanV = spanV.clamp(0.05, 1.0);

    final halfU = spanU / 2.0;
    final halfV = spanV / 2.0;
    final clampedCx = centerX.clamp(halfU, 1.0 - halfU);
    final clampedCy = centerY.clamp(halfV, 1.0 - halfV);

    return NormalizedCropRect(
      minU: clampedCx - halfU,
      minV: clampedCy - halfV,
      spanU: spanU,
      spanV: spanV,
      clampedCenterX: clampedCx,
      clampedCenterY: clampedCy,
    );
  }

  static String encodeCropPathJson(List<CropKeyframe> keyframes) {
    return jsonEncode({
      'version': 1,
      'keyframes': keyframes.map((k) => k.toJson()).toList(),
    });
  }
}
