import 'dart:convert';
import 'package:drift/drift.dart';
import '../../platform/camera_api.g.dart';
import '../db/app_database.dart';

/// Persists device capability probes + dry-run verification keyed by
/// deviceModel + osVersion + appVersion.
class CapabilityCacheRepository {
  CapabilityCacheRepository(this._db);

  final AppDatabase _db;

  static const String _cacheSchemaVersion = 'media3_192';

  static String buildCacheKey({
    required String deviceModel,
    required String osVersion,
    required String appVersion,
  }) {
    return '$deviceModel|$osVersion|$appVersion|$_cacheSchemaVersion';
  }

  Future<CapabilityCache?> loadForDevice({
    required String deviceModel,
    required String osVersion,
    required String appVersion,
  }) {
    final key = buildCacheKey(
      deviceModel: deviceModel,
      osVersion: osVersion,
      appVersion: appVersion,
    );
    return (_db.select(_db.capabilityCaches)
          ..where((tbl) => tbl.cacheKey.equals(key)))
        .getSingleOrNull();
  }

  Future<void> saveProbe(DeviceCapabilities capabilities) async {
    final key = buildCacheKey(
      deviceModel: capabilities.deviceModel,
      osVersion: capabilities.osVersion,
      appVersion: capabilities.appVersion,
    );
    final summary = jsonEncode({
      'platform': capabilities.platform,
      'lenses': capabilities.lenses.length,
      'encoders': capabilities.videoEncoders.length,
      'audioInputs': capabilities.audioInputs.length,
      'probedDualTier': capabilities.probedDualTier.name,
      'dualTierVerifiedByDryRun': capabilities.dualTierVerifiedByDryRun,
      'dualTierReason': capabilities.dualTierReason,
      'probedAtEpochMs': capabilities.probedAtEpochMs,
    });

    await _db.into(_db.capabilityCaches).insertOnConflictUpdate(
          CapabilityCachesCompanion.insert(
            cacheKey: key,
            deviceModel: capabilities.deviceModel,
            osVersion: capabilities.osVersion,
            appVersion: capabilities.appVersion,
            payloadJson: summary,
            verifiedDualTier: capabilities.probedDualTier.name,
            dryRunPassed: Value(capabilities.dualTierVerifiedByDryRun),
            updatedAt: DateTime.now(),
          ),
        );
  }

  Future<void> saveDryRunVerification({
    required DeviceCapabilities capabilities,
    required DryRunResult dryRun,
  }) async {
    final key = buildCacheKey(
      deviceModel: capabilities.deviceModel,
      osVersion: capabilities.osVersion,
      appVersion: capabilities.appVersion,
    );
    final passed = dryRun.verifiedTier != DualRecordingTier.tierD;
    final summary = jsonEncode({
      'platform': capabilities.platform,
      'probedDualTier': dryRun.verifiedTier.name,
      'dualTierVerifiedByDryRun': passed,
      'tier60FpsSupported': dryRun.tier60FpsSupported,
      'dualTierReason': dryRun.reason,
      'notes': dryRun.notes,
      'verifiedAtEpochMs': DateTime.now().millisecondsSinceEpoch,
    });

    await _db.into(_db.capabilityCaches).insertOnConflictUpdate(
          CapabilityCachesCompanion.insert(
            cacheKey: key,
            deviceModel: capabilities.deviceModel,
            osVersion: capabilities.osVersion,
            appVersion: capabilities.appVersion,
            payloadJson: summary,
            verifiedDualTier: dryRun.verifiedTier.name,
            dryRunPassed: Value(passed),
            updatedAt: DateTime.now(),
          ),
        );
  }
}
