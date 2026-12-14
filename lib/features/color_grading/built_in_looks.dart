import 'dart:convert';
import 'dart:typed_data';
import '../../platform/camera_api.g.dart';

class ColorGradeState {
  const ColorGradeState({
    this.lookId = 'natural',
    this.exposure = 0.0,
    this.contrast = 0.0,
    this.saturation = 0.0,
    this.temperature = 0.0,
    this.tint = 0.0,
    this.highlights = 0.0,
    this.shadows = 0.0,
    this.whites = 0.0,
    this.blacks = 0.0,
    this.sharpness = 0.0,
    this.lutIntensity = 1.0,
    this.splitPreviewPosition = 1.0,
    this.bakeIntoRecording = false,
    this.lutSize = 0,
    this.lutTitle,
    this.lutRgbaBytes,
    this.activeLutFilePath,
  });

  final String lookId;
  final double exposure;
  final double contrast;
  final double saturation;
  final double temperature;
  final double tint;
  final double highlights;
  final double shadows;
  final double whites;
  final double blacks;
  final double sharpness;
  final double lutIntensity;
  final double splitPreviewPosition;
  final bool bakeIntoRecording;
  final int lutSize;
  final String? lutTitle;
  final Uint8List? lutRgbaBytes;
  final String? activeLutFilePath;

  String get displayLabel {
    if (lutSize > 0 || (lutTitle != null && lutTitle!.trim().isNotEmpty)) {
      return lutTitle?.trim().isNotEmpty == true
          ? lutTitle!.trim()
          : 'Custom Color Profile';
    }
    for (final b in BuiltInLooks.all) {
      if (b.id == lookId) return b.name;
    }
    return lookId.isEmpty ? 'Natural' : lookId;
  }

  bool get isIdentity =>
      exposure == 0.0 &&
      contrast == 0.0 &&
      saturation == 0.0 &&
      temperature == 0.0 &&
      tint == 0.0 &&
      highlights == 0.0 &&
      shadows == 0.0 &&
      whites == 0.0 &&
      blacks == 0.0 &&
      sharpness == 0.0 &&
      lutSize == 0;

  ColorLookConfig toPigeon() {
    return ColorLookConfig(
      lookId: lookId,
      exposure: exposure,
      contrast: contrast,
      saturation: saturation,
      temperature: temperature,
      tint: tint,
      highlights: highlights,
      shadows: shadows,
      whites: whites,
      blacks: blacks,
      sharpness: sharpness,
      lutIntensity: lutIntensity,
      splitPreviewPosition: splitPreviewPosition,
      bakeIntoRecording: bakeIntoRecording,
      lutSize: lutSize,
      lutRgbaBytes: lutRgbaBytes,
    );
  }

  Map<String, dynamic> toJson() => {
        'lookId': lookId,
        'exposure': exposure,
        'contrast': contrast,
        'saturation': saturation,
        'temperature': temperature,
        'tint': tint,
        'highlights': highlights,
        'shadows': shadows,
        'whites': whites,
        'blacks': blacks,
        'sharpness': sharpness,
        'lutIntensity': lutIntensity,
        'bakeIntoRecording': bakeIntoRecording,
        'lutTitle': lutTitle,
        'activeLutFilePath': activeLutFilePath,
      };

  String encodeJson() => jsonEncode(toJson());

  factory ColorGradeState.fromJson(Map<String, dynamic> map) {
    return ColorGradeState(
      lookId: map['lookId'] as String? ?? 'natural',
      exposure: (map['exposure'] as num?)?.toDouble() ?? 0.0,
      contrast: (map['contrast'] as num?)?.toDouble() ?? 0.0,
      saturation: (map['saturation'] as num?)?.toDouble() ?? 0.0,
      temperature: (map['temperature'] as num?)?.toDouble() ?? 0.0,
      tint: (map['tint'] as num?)?.toDouble() ?? 0.0,
      highlights: (map['highlights'] as num?)?.toDouble() ?? 0.0,
      shadows: (map['shadows'] as num?)?.toDouble() ?? 0.0,
      whites: (map['whites'] as num?)?.toDouble() ?? 0.0,
      blacks: (map['blacks'] as num?)?.toDouble() ?? 0.0,
      sharpness: (map['sharpness'] as num?)?.toDouble() ?? 0.0,
      lutIntensity: (map['lutIntensity'] as num?)?.toDouble() ?? 1.0,
      bakeIntoRecording: map['bakeIntoRecording'] as bool? ?? false,
      lutTitle: map['lutTitle'] as String?,
      activeLutFilePath: map['activeLutFilePath'] as String?,
    );
  }

  ColorGradeState copyWith({
    String? lookId,
    double? exposure,
    double? contrast,
    double? saturation,
    double? temperature,
    double? tint,
    double? highlights,
    double? shadows,
    double? whites,
    double? blacks,
    double? sharpness,
    double? lutIntensity,
    double? splitPreviewPosition,
    bool? bakeIntoRecording,
    int? lutSize,
    String? lutTitle,
    Uint8List? lutRgbaBytes,
    String? activeLutFilePath,
    bool clearLut = false,
  }) {
    return ColorGradeState(
      lookId: lookId ?? this.lookId,
      exposure: exposure ?? this.exposure,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      temperature: temperature ?? this.temperature,
      tint: tint ?? this.tint,
      highlights: highlights ?? this.highlights,
      shadows: shadows ?? this.shadows,
      whites: whites ?? this.whites,
      blacks: blacks ?? this.blacks,
      sharpness: sharpness ?? this.sharpness,
      lutIntensity: lutIntensity ?? this.lutIntensity,
      splitPreviewPosition: splitPreviewPosition ?? this.splitPreviewPosition,
      bakeIntoRecording: bakeIntoRecording ?? this.bakeIntoRecording,
      lutSize: clearLut ? 0 : (lutSize ?? this.lutSize),
      lutTitle: clearLut ? null : (lutTitle ?? this.lutTitle),
      lutRgbaBytes: clearLut ? null : (lutRgbaBytes ?? this.lutRgbaBytes),
      activeLutFilePath:
          clearLut ? null : (activeLutFilePath ?? this.activeLutFilePath),
    );
  }
}

class BuiltInLook {
  const BuiltInLook({
    required this.id,
    required this.name,
    required this.grade,
  });

  final String id;
  final String name;
  final ColorGradeState grade;
}

abstract final class BuiltInLooks {
  static const List<BuiltInLook> all = [
    BuiltInLook(
      id: 'natural',
      name: 'Natural',
      grade: ColorGradeState(lookId: 'natural'),
    ),
    BuiltInLook(
      id: 'cinematic',
      name: 'Cinematic',
      grade: ColorGradeState(
        lookId: 'cinematic',
        contrast: 0.18,
        saturation: -0.08,
        temperature: -8.0,
        highlights: -0.22,
        shadows: 0.12,
        blacks: -0.08,
      ),
    ),
    BuiltInLook(
      id: 'film',
      name: 'Film',
      grade: ColorGradeState(
        lookId: 'film',
        contrast: 0.12,
        saturation: -0.12,
        temperature: 10.0,
        highlights: -0.15,
        blacks: 0.10,
      ),
    ),
    BuiltInLook(
      id: 'warm',
      name: 'Warm',
      grade: ColorGradeState(
        lookId: 'warm',
        temperature: 28.0,
        tint: 4.0,
        saturation: 0.10,
      ),
    ),
    BuiltInLook(
      id: 'cool',
      name: 'Cool',
      grade: ColorGradeState(
        lookId: 'cool',
        temperature: -26.0,
        tint: -6.0,
        contrast: 0.08,
      ),
    ),
    BuiltInLook(
      id: 'vintage',
      name: 'Vintage',
      grade: ColorGradeState(
        lookId: 'vintage',
        contrast: -0.10,
        saturation: -0.24,
        temperature: 16.0,
        blacks: 0.16,
        highlights: -0.18,
      ),
    ),
    BuiltInLook(
      id: 'vivid',
      name: 'Vivid',
      grade: ColorGradeState(
        lookId: 'vivid',
        contrast: 0.22,
        saturation: 0.30,
        whites: 0.10,
        sharpness: 0.25,
      ),
    ),
    BuiltInLook(
      id: 'moody',
      name: 'Moody',
      grade: ColorGradeState(
        lookId: 'moody',
        exposure: -0.20,
        contrast: 0.25,
        saturation: -0.22,
        shadows: -0.18,
        blacks: -0.14,
      ),
    ),
    BuiltInLook(
      id: 'documentary',
      name: 'Documentary',
      grade: ColorGradeState(
        lookId: 'documentary',
        contrast: 0.08,
        saturation: -0.05,
        shadows: 0.15,
        highlights: -0.12,
        sharpness: 0.20,
      ),
    ),
    BuiltInLook(
      id: 'bw',
      name: 'B&W',
      grade: ColorGradeState(
        lookId: 'bw',
        contrast: 0.28,
        saturation: -1.0,
        whites: 0.12,
        blacks: -0.15,
      ),
    ),
  ];
}
