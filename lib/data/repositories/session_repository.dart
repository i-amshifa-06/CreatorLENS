import 'dart:convert';
import 'dart:io';
import 'package:drift/drift.dart';
import '../../platform/camera_api.g.dart';
import '../db/app_database.dart';

class RecordedOutputItem {
  const RecordedOutputItem({
    required this.role,
    required this.filePath,
    this.galleryUri,
    required this.width,
    required this.height,
    required this.durationMs,
    required this.fileSizeBytes,
    required this.codec,
  });

  final String role;
  final String filePath;
  final String? galleryUri;
  final int width;
  final int height;
  final int durationMs;
  final int fileSizeBytes;
  final String codec;

  Map<String, dynamic> toJson() => {
        'role': role,
        'filePath': filePath,
        'galleryUri': galleryUri,
        'width': width,
        'height': height,
        'durationMs': durationMs,
        'fileSizeBytes': fileSizeBytes,
        'codec': codec,
      };

  factory RecordedOutputItem.fromJson(Map<String, dynamic> map) {
    return RecordedOutputItem(
      role: map['role'] as String? ?? 'single',
      filePath: map['filePath'] as String? ?? '',
      galleryUri: map['galleryUri'] as String?,
      width: (map['width'] as num?)?.toInt() ?? 0,
      height: (map['height'] as num?)?.toInt() ?? 0,
      durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
      fileSizeBytes: (map['fileSizeBytes'] as num?)?.toInt() ?? 0,
      codec: map['codec'] as String? ?? 'h264',
    );
  }
}

class SessionRepository {
  SessionRepository(this._db);

  final AppDatabase _db;

  Future<void> markSessionRecording({
    required String sessionId,
    required String deviceModel,
    required String osVersion,
    required RecordingConfig config,
    String? lookParamsJson,
    String? lutPath,
  }) async {
    await _db.into(_db.recordingSessions).insertOnConflictUpdate(
          RecordingSessionsCompanion.insert(
            id: sessionId,
            createdAt: DateTime.now(),
            deviceSnapshotJson: jsonEncode({
              'deviceModel': deviceModel,
              'osVersion': osVersion,
            }),
            settingsSnapshotJson: jsonEncode({
              'cameraId': config.cameraId,
              'outputMode': config.outputMode.name,
              'dualTier': config.dualTier.name,
              'width': config.width,
              'height': config.height,
              'secondaryWidth': config.secondaryWidth,
              'secondaryHeight': config.secondaryHeight,
              'fps': config.fps,
              'codec': config.codec.name,
              'videoBitrateBps': config.videoBitrateBps,
              'secondaryVideoBitrateBps': config.secondaryVideoBitrateBps,
              'audioSampleRate': config.audioSampleRate,
              'audioBitrateBps': config.audioBitrateBps,
              'enableAudio': config.enableAudio,
            }),
            outputsJson: '[]',
            lookParamsJson: Value(lookParamsJson),
            lutPath: Value(lutPath),
            status: 'recording',
          ),
        );
  }

  Future<void> markSessionFinalized({
    required String sessionId,
    required List<RecordedOutputItem> outputs,
    String? cropPathJson,
  }) async {
    await (_db.update(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .write(
      RecordingSessionsCompanion(
        outputsJson: Value(jsonEncode(outputs.map((o) => o.toJson()).toList())),
        cropPathJson: Value(cropPathJson),
        status: const Value('finalized'),
      ),
    );
  }

  Future<void> markSessionRecovered({
    required String sessionId,
    required List<RecordedOutputItem> outputs,
  }) async {
    await (_db.update(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .write(
      RecordingSessionsCompanion(
        outputsJson: Value(jsonEncode(outputs.map((o) => o.toJson()).toList())),
        status: const Value('recovered'),
      ),
    );
  }

  Future<void> appendOutputToSession({
    required String sessionId,
    required RecordedOutputItem additionalOutput,
  }) async {
    final row = await (_db.select(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .getSingleOrNull();
    if (row == null) return;
    final current = parseOutputs(row.outputsJson);
    current.add(additionalOutput);
    await (_db.update(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .write(
      RecordingSessionsCompanion(
        outputsJson: Value(jsonEncode(current.map((o) => o.toJson()).toList())),
      ),
    );
  }

  Future<void> renameSession(String sessionId, String newTitle) async {
    await (_db.update(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .write(RecordingSessionsCompanion(title: Value(newTitle)));
  }

  Future<void> deleteSession(String sessionId, {bool deleteLocalFiles = true}) async {
    final row = await (_db.select(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .getSingleOrNull();
    if (row != null && deleteLocalFiles) {
      for (final output in parseOutputs(row.outputsJson)) {
        try {
          final file = File(output.filePath);
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
      }
    }
    await (_db.delete(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .go();
  }

  Future<void> markSessionFailed(String sessionId) async {
    await (_db.update(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(sessionId)))
        .write(
      const RecordingSessionsCompanion(
        status: Value('failed'),
      ),
    );
  }

  Future<List<RecordingSession>> findInterruptedSessions() {
    return (_db.select(_db.recordingSessions)
          ..where((tbl) => tbl.status.equals('recording')))
        .get();
  }

  Future<RecordingSession?> findById(String id) {
    return (_db.select(_db.recordingSessions)
          ..where((tbl) => tbl.id.equals(id)))
        .getSingleOrNull();
  }

  Stream<List<RecordingSession>> watchSessions() {
    return (_db.select(_db.recordingSessions)
          ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
        .watch();
  }

  Future<List<RecordingSession>> listSessions() {
    return (_db.select(_db.recordingSessions)
          ..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)]))
        .get();
  }

  static List<RecordedOutputItem> parseOutputs(String outputsJson) {
    try {
      final raw = jsonDecode(outputsJson);
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(RecordedOutputItem.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
