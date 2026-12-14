import 'package:drift/drift.dart';

/// Cached hardware probe + dry-run verification keyed by deviceModel + osVersion + appVersion.
class CapabilityCaches extends Table {
  TextColumn get cacheKey => text()();
  TextColumn get deviceModel => text()();
  TextColumn get osVersion => text()();
  TextColumn get appVersion => text()();
  TextColumn get payloadJson => text()();
  TextColumn get verifiedDualTier => text()();
  BoolColumn get dryRunPassed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {cacheKey};
}

/// Recording sessions table.
class RecordingSessions extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get deviceSnapshotJson => text()();
  TextColumn get settingsSnapshotJson => text()();
  TextColumn get outputsJson => text()();
  TextColumn get cropPathJson => text().nullable()();
  TextColumn get lookParamsJson => text().nullable()();
  TextColumn get lutPath => text().nullable()();
  TextColumn get status => text()(); // recording | finalized | recovered | failed

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Saved custom color grading presets & imported .cube LUT references (Phase 7).
class ColorPresets extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get paramsJson => text()();
  TextColumn get lutPath => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Saved full camera & creator shoot presets (Phase 8).
class RecordingPresets extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get configJson => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
