import 'dart:io';

import 'package:creatorlens/core/utils/cube_parser.dart';
import 'package:creatorlens/core/utils/lut_storage.dart';
import 'package:creatorlens/data/db/app_database.dart';
import 'package:creatorlens/data/repositories/preset_repository.dart';
import 'package:creatorlens/features/color_grading/built_in_looks.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

String _buildValid3dCube(int size, {String? title}) {
  final buf = StringBuffer();
  if (title != null) buf.writeln('TITLE "$title"');
  buf.writeln('LUT_3D_SIZE $size');
  for (var b = 0; b < size; b++) {
    for (var g = 0; g < size; g++) {
      for (var r = 0; r < size; r++) {
        final rn = (r / (size - 1)).toStringAsFixed(4);
        final gn = (g / (size - 1)).toStringAsFixed(4);
        final bn = (b / (size - 1)).toStringAsFixed(4);
        buf.writeln('$rn $gn $bn');
      }
    }
  }
  return buf.toString();
}

String _buildValid1dCube(int size) {
  final buf = StringBuffer()
    ..writeln('TITLE "Warm 1D"')
    ..writeln('LUT_1D_SIZE $size');
  for (var i = 0; i < size; i++) {
    final v = (i / (size - 1)).toStringAsFixed(4);
    buf.writeln('$v $v $v');
  }
  return buf.toString();
}

void main() {
  group('CubeLutParser', () {
    test('parses valid 17, 33, and 65 3D .cube files cleanly', () {
      for (final size in [17, 33, 65]) {
        final raw = _buildValid3dCube(size, title: 'Test$size');
        final parsed = CubeLutParser.parse(raw);
        expect(parsed.title, 'Test$size');
        expect(parsed.dimension, CubeLutDimension.threeD);
        expect(parsed.size, size);
        expect(parsed.rgbaBytes.length, size * size * size * 4);
      }
    });

    test('parses valid 1D .cube LUT and expands into 3D RGBA texture bytes', () {
      final raw = _buildValid1dCube(17);
      final parsed = CubeLutParser.parse(raw);
      expect(parsed.dimension, CubeLutDimension.oneD);
      expect(parsed.size, 17);
      expect(parsed.rgbaBytes.length, 17 * 17 * 17 * 4);
      // Black corner -> 0, White corner -> 255
      expect(parsed.rgbaBytes[0], 0);
      expect(parsed.rgbaBytes[parsed.rgbaBytes.length - 2], 255);
      expect(parsed.rgbaBytes[parsed.rgbaBytes.length - 1], 255);
    });

    test('rejects unsupported LUT sizes, truncated counts, and bad domains', () {
      expect(
        () => CubeLutParser.parse(''),
        throwsA(isA<CubeParseException>()),
      );
      expect(
        () => CubeLutParser.parse('LUT_3D_SIZE 16\n0 0 0'),
        throwsA(isA<CubeParseException>()),
      );
      expect(
        () => CubeLutParser.parse('LUT_3D_SIZE 17\n0.0 0.0 0.0\n0.5 0.5 0.5'),
        throwsA(isA<CubeParseException>()),
      );
      expect(
        () => CubeLutParser.parse(
          'DOMAIN_MIN 1.0 0.0 0.0\nDOMAIN_MAX 0.5 1.0 1.0\nLUT_1D_SIZE 17\n',
        ),
        throwsA(isA<CubeParseException>()),
      );
    });

    test('strips UTF-8 BOM and extracts titles cleanly from filenames with spaces', () {
      final raw = '\uFEFF${_buildValid3dCube(33)}';
      final fallback = CubeLutParser.titleFromFileName('My Cinematic Look 33.cube');
      final parsed = CubeLutParser.parse(raw, fallbackTitle: fallback);
      expect(parsed.title, 'My Cinematic Look 33');
      expect(parsed.size, 33);
      expect(parsed.rgbaBytes.length, 33 * 33 * 33 * 4);

      expect(
        () => CubeLutParser.validateFileName('not_a_lut.png'),
        throwsA(isA<CubeParseException>()),
      );
    });
  });

  group('LutStorage persistence', () {
    test('persists imported 33-size .cube file and restores LUT bytes across restart', () async {
      final tempDir = await Directory.systemTemp.createTemp('creatorlens_lut_test_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final presetRepo = PresetRepository(db);
      final storage = LutStorage(docsDirProvider: () async => tempDir);

      final raw33 = _buildValid3dCube(33, title: 'Cinematic One');
      final parsed = CubeLutParser.parse(raw33);
      final savedPath = await storage.saveImportedCubeFile(
        fileName: 'CREATORLENS Cinematic One 33.cube',
        rawCubeText: raw33,
      );

      final grade = ColorGradeState(
        lookId: 'custom_lut',
        lutSize: parsed.size,
        lutTitle: parsed.title,
        lutRgbaBytes: parsed.rgbaBytes,
        activeLutFilePath: savedPath,
      );

      await storage.saveActiveColorGrade(grade);
      await presetRepo.saveColorPreset(
        id: LutStorage.presetIdForName(parsed.title),
        name: parsed.title,
        grade: grade,
        lutPath: savedPath,
      );

      // Simulate cold restart with fresh LutStorage instance
      final freshStorage = LutStorage(docsDirProvider: () async => tempDir);
      final restoredActive = await freshStorage.loadActiveColorGrade();
      expect(restoredActive, isNotNull);
      expect(restoredActive!.lutSize, 33);
      expect(restoredActive.lutTitle, 'Cinematic One');
      expect(restoredActive.lutRgbaBytes, isNotNull);
      expect(restoredActive.lutRgbaBytes!.length, 33 * 33 * 33 * 4);

      final presets = await presetRepo.watchColorPresets().first;
      expect(presets.length, 1);
      final restoredFromPreset = await freshStorage.loadGradeFromPreset(
        presets.first,
        bakeIntoRecording: false,
      );
      expect(restoredFromPreset.lutSize, 33);
      expect(restoredFromPreset.lutRgbaBytes!.length, 33 * 33 * 33 * 4);
    });
  });
}
