import 'dart:typed_data';

class CubeParseException implements Exception {
  const CubeParseException(this.message);
  final String message;

  @override
  String toString() => 'CubeParseException: $message';
}

enum CubeLutDimension { oneD, threeD }

class ParsedCubeLut {
  const ParsedCubeLut({
    required this.title,
    required this.dimension,
    required this.size,
    required this.domainMin,
    required this.domainMax,
    required this.rgbaBytes,
  });

  final String title;
  final CubeLutDimension dimension;
  final int size;
  final List<double> domainMin;
  final List<double> domainMax;

  /// Packed RGBA8 3D texture payload of length size * size * size * 4.
  /// For 1D LUTs, expands cleanly into a separable 3D cube of size [size].
  final Uint8List rgbaBytes;
}

/// Validates and parses Adobe/Resolve .cube 1D and 3D LUT files (sizes 17, 33, 65).
abstract final class CubeLutParser {
  static const Set<int> supportedSizes = {17, 33, 65};

  static void validateFileName(String fileName) {
    final trimmed = fileName.trim();
    if (trimmed.isEmpty || !trimmed.toLowerCase().endsWith('.cube')) {
      throw CubeParseException(
        'Unsupported file "${trimmed.isEmpty ? 'unknown' : trimmed}". Please select a .cube file.',
      );
    }
  }

  static String titleFromFileName(String fileName) {
    final base = fileName.trim();
    if (base.toLowerCase().endsWith('.cube') && base.length > 5) {
      return base.substring(0, base.length - 5).trim();
    }
    return base.isEmpty ? 'Custom Color Profile' : base;
  }

  static ParsedCubeLut parse(String rawText, {String fallbackTitle = 'Custom LUT'}) {
    final cleanedText = rawText.startsWith('\uFEFF') ? rawText.substring(1) : rawText;
    if (cleanedText.trim().isEmpty) {
      throw const CubeParseException('Empty .cube file.');
    }

    String title = fallbackTitle;
    CubeLutDimension? dimension;
    int? lutSize;
    var domainMin = <double>[0.0, 0.0, 0.0];
    var domainMax = <double>[1.0, 1.0, 1.0];
    final entries = <List<double>>[];

    final lines = cleanedText.split(RegExp(r'\r?\n'));
    for (var lineIdx = 0; lineIdx < lines.length; lineIdx++) {
      final raw = lines[lineIdx].trim();
      if (raw.isEmpty || raw.startsWith('#')) continue;

      if (raw.startsWith('TITLE')) {
        final match = RegExp(r'^TITLE\s+"?([^"]+)"?$').firstMatch(raw);
        if (match != null) {
          title = match.group(1)!.trim();
        }
        continue;
      }

      if (raw.startsWith('LUT_1D_SIZE')) {
        if (dimension != null) {
          throw const CubeParseException('Duplicate LUT size declaration.');
        }
        final parts = raw.split(RegExp(r'\s+'));
        final parsed = parts.length == 2 ? int.tryParse(parts[1]) : null;
        if (parsed == null || !supportedSizes.contains(parsed)) {
          throw CubeParseException(
            'Unsupported LUT_1D_SIZE "${parts.length > 1 ? parts[1] : ''}". Supported sizes: 17, 33, 65.',
          );
        }
        dimension = CubeLutDimension.oneD;
        lutSize = parsed;
        continue;
      }

      if (raw.startsWith('LUT_3D_SIZE')) {
        if (dimension != null) {
          throw const CubeParseException('Duplicate LUT size declaration.');
        }
        final parts = raw.split(RegExp(r'\s+'));
        final parsed = parts.length == 2 ? int.tryParse(parts[1]) : null;
        if (parsed == null || !supportedSizes.contains(parsed)) {
          throw CubeParseException(
            'Unsupported LUT_3D_SIZE "${parts.length > 1 ? parts[1] : ''}". Supported sizes: 17, 33, 65.',
          );
        }
        dimension = CubeLutDimension.threeD;
        lutSize = parsed;
        continue;
      }

      if (raw.startsWith('DOMAIN_MIN')) {
        domainMin = _parseTriplet(raw.substring('DOMAIN_MIN'.length), lineIdx + 1);
        continue;
      }

      if (raw.startsWith('DOMAIN_MAX')) {
        domainMax = _parseTriplet(raw.substring('DOMAIN_MAX'.length), lineIdx + 1);
        continue;
      }

      if (raw.startsWith('LUT_1D_INPUT_RANGE') || raw.startsWith('LUT_3D_INPUT_RANGE')) {
        continue;
      }

      // Data row
      final triplet = _parseTriplet(raw, lineIdx + 1);
      entries.add(triplet);
    }

    if (dimension == null || lutSize == null) {
      throw const CubeParseException('Missing LUT_1D_SIZE or LUT_3D_SIZE header.');
    }

    for (var c = 0; c < 3; c++) {
      if (domainMax[c] <= domainMin[c]) {
        throw const CubeParseException('Invalid DOMAIN_MIN / DOMAIN_MAX bounds.');
      }
    }

    final expectedCount =
        dimension == CubeLutDimension.oneD ? lutSize : lutSize * lutSize * lutSize;
    if (entries.length != expectedCount) {
      throw CubeParseException(
        'Expected $expectedCount LUT entries for ${dimension.name} size $lutSize, found ${entries.length}.',
      );
    }

    final rgba = Uint8List(lutSize * lutSize * lutSize * 4);
    if (dimension == CubeLutDimension.threeD) {
      for (var i = 0; i < entries.length; i++) {
        final rgb = entries[i];
        final r = _normalizeToByte(rgb[0], domainMin[0], domainMax[0]);
        final g = _normalizeToByte(rgb[1], domainMin[1], domainMax[1]);
        final b = _normalizeToByte(rgb[2], domainMin[2], domainMax[2]);
        final base = i * 4;
        rgba[base] = r;
        rgba[base + 1] = g;
        rgba[base + 2] = b;
        rgba[base + 3] = 255;
      }
    } else {
      // Expand separable 1D LUT into 3D texture (red varies fastest -> blue slowest).
      var outIdx = 0;
      for (var bIdx = 0; bIdx < lutSize; bIdx++) {
        final bVal = _normalizeToByte(entries[bIdx][2], domainMin[2], domainMax[2]);
        for (var gIdx = 0; gIdx < lutSize; gIdx++) {
          final gVal = _normalizeToByte(entries[gIdx][1], domainMin[1], domainMax[1]);
          for (var rIdx = 0; rIdx < lutSize; rIdx++) {
            final rVal = _normalizeToByte(entries[rIdx][0], domainMin[0], domainMax[0]);
            rgba[outIdx++] = rVal;
            rgba[outIdx++] = gVal;
            rgba[outIdx++] = bVal;
            rgba[outIdx++] = 255;
          }
        }
      }
    }

    return ParsedCubeLut(
      title: title,
      dimension: dimension,
      size: lutSize,
      domainMin: domainMin,
      domainMax: domainMax,
      rgbaBytes: rgba,
    );
  }

  static List<double> _parseTriplet(String text, int lineNumber) {
    final parts = text.trim().split(RegExp(r'\s+'));
    if (parts.length != 3) {
      throw CubeParseException('Malformed RGB triplet on line $lineNumber.');
    }
    final r = double.tryParse(parts[0]);
    final g = double.tryParse(parts[1]);
    final b = double.tryParse(parts[2]);
    if (r == null || g == null || b == null || r.isNaN || g.isNaN || b.isNaN) {
      throw CubeParseException('Non-numeric LUT value on line $lineNumber.');
    }
    return [r, g, b];
  }

  static int _normalizeToByte(double v, double min, double max) {
    final norm = ((v - min) / (max - min)).clamp(0.0, 1.0);
    return (norm * 255.0).round().clamp(0, 255);
  }
}
