import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/db/app_database.dart';
import '../../features/color_grading/built_in_looks.dart';
import 'cube_parser.dart';

/// Persists imported `.cube` LUT files into app-private storage so they stay
/// readable across restarts without requiring broad storage permissions, and
/// tracks the active ColorGradeState across cold launches.
class LutStorage {
  LutStorage({this.docsDirProvider});

  final Future<Directory> Function()? docsDirProvider;
  String? _inMemoryActiveJson;
  final Map<String, String> _inMemoryFiles = {};

  bool get _useInMemoryTestFallback =>
      docsDirProvider == null &&
      Platform.environment.containsKey('FLUTTER_TEST');

  Future<Directory> _lutsDir() async {
    final provider = docsDirProvider ?? getApplicationDocumentsDirectory;
    final docs = await provider();
    final dir = Directory(p.join(docs.path, 'luts'));
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    return dir;
  }

  Future<File> _activeStateFile() async {
    final dir = await _lutsDir();
    return File(p.join(dir.path, 'active_color_grade.json'));
  }

  static String presetIdForName(String name) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'lut_${slug.isEmpty ? 'custom' : slug}';
  }

  Future<String> saveImportedCubeFile({
    required String fileName,
    required String rawCubeText,
  }) async {
    final safeBase = fileName
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final finalName = safeBase.toLowerCase().endsWith('.cube')
        ? safeBase
        : '${safeBase.isEmpty ? 'custom_lut' : safeBase}.cube';
    if (_useInMemoryTestFallback) {
      final virtualPath = 'memory://luts/$finalName';
      _inMemoryFiles[virtualPath] = rawCubeText;
      return virtualPath;
    }
    final dir = await _lutsDir();
    final outFile = File(p.join(dir.path, finalName));
    outFile.writeAsStringSync(rawCubeText, flush: true);
    return outFile.path;
  }

  Future<void> saveActiveColorGrade(ColorGradeState grade) async {
    try {
      if (_useInMemoryTestFallback) {
        _inMemoryActiveJson = grade.encodeJson();
        return;
      }
      final file = await _activeStateFile();
      file.writeAsStringSync(grade.encodeJson(), flush: true);
    } catch (_) {}
  }

  Future<ColorGradeState?> loadActiveColorGrade() async {
    try {
      if (_useInMemoryTestFallback) {
        if (_inMemoryActiveJson == null) return null;
        final decoded = jsonDecode(_inMemoryActiveJson!);
        if (decoded is! Map<String, dynamic>) return null;
        final restored = ColorGradeState.fromJson(decoded);
        return await _attachLutBytesIfPresent(
            restored, restored.activeLutFilePath);
      }
      final file = await _activeStateFile();
      if (!file.existsSync()) return null;
      final decoded = jsonDecode(file.readAsStringSync());
      if (decoded is! Map<String, dynamic>) return null;
      final restored = ColorGradeState.fromJson(decoded);
      return await _attachLutBytesIfPresent(restored, restored.activeLutFilePath);
    } catch (_) {
      return null;
    }
  }

  Future<ColorGradeState> loadGradeFromPreset(
    ColorPreset preset, {
    required bool bakeIntoRecording,
  }) async {
    final map = jsonDecode(preset.paramsJson) as Map<String, dynamic>;
    final base = ColorGradeState.fromJson(map).copyWith(
      bakeIntoRecording: bakeIntoRecording,
    );
    return loadGradeWithLutBytes(
      base,
      fallbackLutPath: preset.lutPath,
    );
  }

  Future<ColorGradeState> loadGradeWithLutBytes(
    ColorGradeState base, {
    String? fallbackLutPath,
  }) async {
    final candidatePath = base.activeLutFilePath ?? fallbackLutPath;
    return _attachLutBytesIfPresent(base, candidatePath);
  }

  Future<ColorGradeState> _attachLutBytesIfPresent(
    ColorGradeState base,
    String? candidatePath,
  ) async {
    if (candidatePath == null || candidatePath.trim().isEmpty) {
      return base;
    }
    try {
      String? raw;
      if (candidatePath.startsWith('memory://')) {
        raw = _inMemoryFiles[candidatePath];
      } else {
        final file = File(candidatePath);
        if (file.existsSync()) {
          raw = file.readAsStringSync();
        }
      }
      if (raw == null) return base;
      final parsed = CubeLutParser.parse(
        raw,
        fallbackTitle: base.lutTitle ??
            CubeLutParser.titleFromFileName(p.basename(candidatePath)),
      );
      return base.copyWith(
        lookId: base.lookId == 'natural' ? 'custom_lut' : base.lookId,
        lutSize: parsed.size,
        lutTitle: parsed.title,
        lutRgbaBytes: parsed.rgbaBytes,
        activeLutFilePath: candidatePath,
      );
    } catch (_) {
      return base;
    }
  }
}
