import 'dart:convert';
import 'package:drift/drift.dart';
import '../../features/color_grading/built_in_looks.dart';
import '../db/app_database.dart';

class PresetRepository {
  PresetRepository(this._db);

  final AppDatabase _db;

  // Color Presets
  Stream<List<ColorPreset>> watchColorPresets() {
    return (_db.select(_db.colorPresets)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> saveColorPreset({
    required String id,
    required String name,
    required ColorGradeState grade,
    String? lutPath,
  }) async {
    await _db.into(_db.colorPresets).insertOnConflictUpdate(
          ColorPresetsCompanion.insert(
            id: id,
            name: name,
            paramsJson: grade.encodeJson(),
            lutPath: Value(lutPath),
            createdAt: DateTime.now(),
          ),
        );
  }

  Future<void> renameColorPreset(String id, String newName) async {
    await (_db.update(_db.colorPresets)..where((t) => t.id.equals(id))).write(
      ColorPresetsCompanion(name: Value(newName)),
    );
  }

  Future<void> deleteColorPreset(String id) async {
    await (_db.delete(_db.colorPresets)..where((t) => t.id.equals(id))).go();
  }

  // Recording Presets
  Stream<List<RecordingPreset>> watchRecordingPresets() {
    return (_db.select(_db.recordingPresets)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Future<void> saveRecordingPreset({
    required String id,
    required String name,
    required Map<String, dynamic> config,
  }) async {
    await _db.into(_db.recordingPresets).insertOnConflictUpdate(
          RecordingPresetsCompanion.insert(
            id: id,
            name: name,
            configJson: jsonEncode(config),
            createdAt: DateTime.now(),
          ),
        );
  }

  Future<void> deleteRecordingPreset(String id) async {
    await (_db.delete(_db.recordingPresets)..where((t) => t.id.equals(id)))
        .go();
  }
}
