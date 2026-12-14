// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $CapabilityCachesTable extends CapabilityCaches
    with TableInfo<$CapabilityCachesTable, CapabilityCache> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CapabilityCachesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _cacheKeyMeta = const VerificationMeta(
    'cacheKey',
  );
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
    'cache_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceModelMeta = const VerificationMeta(
    'deviceModel',
  );
  @override
  late final GeneratedColumn<String> deviceModel = GeneratedColumn<String>(
    'device_model',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _osVersionMeta = const VerificationMeta(
    'osVersion',
  );
  @override
  late final GeneratedColumn<String> osVersion = GeneratedColumn<String>(
    'os_version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _appVersionMeta = const VerificationMeta(
    'appVersion',
  );
  @override
  late final GeneratedColumn<String> appVersion = GeneratedColumn<String>(
    'app_version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _verifiedDualTierMeta = const VerificationMeta(
    'verifiedDualTier',
  );
  @override
  late final GeneratedColumn<String> verifiedDualTier = GeneratedColumn<String>(
    'verified_dual_tier',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dryRunPassedMeta = const VerificationMeta(
    'dryRunPassed',
  );
  @override
  late final GeneratedColumn<bool> dryRunPassed = GeneratedColumn<bool>(
    'dry_run_passed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("dry_run_passed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    cacheKey,
    deviceModel,
    osVersion,
    appVersion,
    payloadJson,
    verifiedDualTier,
    dryRunPassed,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'capability_caches';
  @override
  VerificationContext validateIntegrity(
    Insertable<CapabilityCache> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('cache_key')) {
      context.handle(
        _cacheKeyMeta,
        cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('device_model')) {
      context.handle(
        _deviceModelMeta,
        deviceModel.isAcceptableOrUnknown(
          data['device_model']!,
          _deviceModelMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deviceModelMeta);
    }
    if (data.containsKey('os_version')) {
      context.handle(
        _osVersionMeta,
        osVersion.isAcceptableOrUnknown(data['os_version']!, _osVersionMeta),
      );
    } else if (isInserting) {
      context.missing(_osVersionMeta);
    }
    if (data.containsKey('app_version')) {
      context.handle(
        _appVersionMeta,
        appVersion.isAcceptableOrUnknown(data['app_version']!, _appVersionMeta),
      );
    } else if (isInserting) {
      context.missing(_appVersionMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('verified_dual_tier')) {
      context.handle(
        _verifiedDualTierMeta,
        verifiedDualTier.isAcceptableOrUnknown(
          data['verified_dual_tier']!,
          _verifiedDualTierMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_verifiedDualTierMeta);
    }
    if (data.containsKey('dry_run_passed')) {
      context.handle(
        _dryRunPassedMeta,
        dryRunPassed.isAcceptableOrUnknown(
          data['dry_run_passed']!,
          _dryRunPassedMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {cacheKey};
  @override
  CapabilityCache map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CapabilityCache(
      cacheKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cache_key'],
      )!,
      deviceModel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_model'],
      )!,
      osVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}os_version'],
      )!,
      appVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}app_version'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      verifiedDualTier: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}verified_dual_tier'],
      )!,
      dryRunPassed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}dry_run_passed'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $CapabilityCachesTable createAlias(String alias) {
    return $CapabilityCachesTable(attachedDatabase, alias);
  }
}

class CapabilityCache extends DataClass implements Insertable<CapabilityCache> {
  final String cacheKey;
  final String deviceModel;
  final String osVersion;
  final String appVersion;
  final String payloadJson;
  final String verifiedDualTier;
  final bool dryRunPassed;
  final DateTime updatedAt;
  const CapabilityCache({
    required this.cacheKey,
    required this.deviceModel,
    required this.osVersion,
    required this.appVersion,
    required this.payloadJson,
    required this.verifiedDualTier,
    required this.dryRunPassed,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['cache_key'] = Variable<String>(cacheKey);
    map['device_model'] = Variable<String>(deviceModel);
    map['os_version'] = Variable<String>(osVersion);
    map['app_version'] = Variable<String>(appVersion);
    map['payload_json'] = Variable<String>(payloadJson);
    map['verified_dual_tier'] = Variable<String>(verifiedDualTier);
    map['dry_run_passed'] = Variable<bool>(dryRunPassed);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  CapabilityCachesCompanion toCompanion(bool nullToAbsent) {
    return CapabilityCachesCompanion(
      cacheKey: Value(cacheKey),
      deviceModel: Value(deviceModel),
      osVersion: Value(osVersion),
      appVersion: Value(appVersion),
      payloadJson: Value(payloadJson),
      verifiedDualTier: Value(verifiedDualTier),
      dryRunPassed: Value(dryRunPassed),
      updatedAt: Value(updatedAt),
    );
  }

  factory CapabilityCache.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CapabilityCache(
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      deviceModel: serializer.fromJson<String>(json['deviceModel']),
      osVersion: serializer.fromJson<String>(json['osVersion']),
      appVersion: serializer.fromJson<String>(json['appVersion']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      verifiedDualTier: serializer.fromJson<String>(json['verifiedDualTier']),
      dryRunPassed: serializer.fromJson<bool>(json['dryRunPassed']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'cacheKey': serializer.toJson<String>(cacheKey),
      'deviceModel': serializer.toJson<String>(deviceModel),
      'osVersion': serializer.toJson<String>(osVersion),
      'appVersion': serializer.toJson<String>(appVersion),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'verifiedDualTier': serializer.toJson<String>(verifiedDualTier),
      'dryRunPassed': serializer.toJson<bool>(dryRunPassed),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  CapabilityCache copyWith({
    String? cacheKey,
    String? deviceModel,
    String? osVersion,
    String? appVersion,
    String? payloadJson,
    String? verifiedDualTier,
    bool? dryRunPassed,
    DateTime? updatedAt,
  }) => CapabilityCache(
    cacheKey: cacheKey ?? this.cacheKey,
    deviceModel: deviceModel ?? this.deviceModel,
    osVersion: osVersion ?? this.osVersion,
    appVersion: appVersion ?? this.appVersion,
    payloadJson: payloadJson ?? this.payloadJson,
    verifiedDualTier: verifiedDualTier ?? this.verifiedDualTier,
    dryRunPassed: dryRunPassed ?? this.dryRunPassed,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  CapabilityCache copyWithCompanion(CapabilityCachesCompanion data) {
    return CapabilityCache(
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      deviceModel: data.deviceModel.present
          ? data.deviceModel.value
          : this.deviceModel,
      osVersion: data.osVersion.present ? data.osVersion.value : this.osVersion,
      appVersion: data.appVersion.present
          ? data.appVersion.value
          : this.appVersion,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      verifiedDualTier: data.verifiedDualTier.present
          ? data.verifiedDualTier.value
          : this.verifiedDualTier,
      dryRunPassed: data.dryRunPassed.present
          ? data.dryRunPassed.value
          : this.dryRunPassed,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CapabilityCache(')
          ..write('cacheKey: $cacheKey, ')
          ..write('deviceModel: $deviceModel, ')
          ..write('osVersion: $osVersion, ')
          ..write('appVersion: $appVersion, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('verifiedDualTier: $verifiedDualTier, ')
          ..write('dryRunPassed: $dryRunPassed, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    cacheKey,
    deviceModel,
    osVersion,
    appVersion,
    payloadJson,
    verifiedDualTier,
    dryRunPassed,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CapabilityCache &&
          other.cacheKey == this.cacheKey &&
          other.deviceModel == this.deviceModel &&
          other.osVersion == this.osVersion &&
          other.appVersion == this.appVersion &&
          other.payloadJson == this.payloadJson &&
          other.verifiedDualTier == this.verifiedDualTier &&
          other.dryRunPassed == this.dryRunPassed &&
          other.updatedAt == this.updatedAt);
}

class CapabilityCachesCompanion extends UpdateCompanion<CapabilityCache> {
  final Value<String> cacheKey;
  final Value<String> deviceModel;
  final Value<String> osVersion;
  final Value<String> appVersion;
  final Value<String> payloadJson;
  final Value<String> verifiedDualTier;
  final Value<bool> dryRunPassed;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const CapabilityCachesCompanion({
    this.cacheKey = const Value.absent(),
    this.deviceModel = const Value.absent(),
    this.osVersion = const Value.absent(),
    this.appVersion = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.verifiedDualTier = const Value.absent(),
    this.dryRunPassed = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CapabilityCachesCompanion.insert({
    required String cacheKey,
    required String deviceModel,
    required String osVersion,
    required String appVersion,
    required String payloadJson,
    required String verifiedDualTier,
    this.dryRunPassed = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : cacheKey = Value(cacheKey),
       deviceModel = Value(deviceModel),
       osVersion = Value(osVersion),
       appVersion = Value(appVersion),
       payloadJson = Value(payloadJson),
       verifiedDualTier = Value(verifiedDualTier),
       updatedAt = Value(updatedAt);
  static Insertable<CapabilityCache> custom({
    Expression<String>? cacheKey,
    Expression<String>? deviceModel,
    Expression<String>? osVersion,
    Expression<String>? appVersion,
    Expression<String>? payloadJson,
    Expression<String>? verifiedDualTier,
    Expression<bool>? dryRunPassed,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (cacheKey != null) 'cache_key': cacheKey,
      if (deviceModel != null) 'device_model': deviceModel,
      if (osVersion != null) 'os_version': osVersion,
      if (appVersion != null) 'app_version': appVersion,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (verifiedDualTier != null) 'verified_dual_tier': verifiedDualTier,
      if (dryRunPassed != null) 'dry_run_passed': dryRunPassed,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CapabilityCachesCompanion copyWith({
    Value<String>? cacheKey,
    Value<String>? deviceModel,
    Value<String>? osVersion,
    Value<String>? appVersion,
    Value<String>? payloadJson,
    Value<String>? verifiedDualTier,
    Value<bool>? dryRunPassed,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return CapabilityCachesCompanion(
      cacheKey: cacheKey ?? this.cacheKey,
      deviceModel: deviceModel ?? this.deviceModel,
      osVersion: osVersion ?? this.osVersion,
      appVersion: appVersion ?? this.appVersion,
      payloadJson: payloadJson ?? this.payloadJson,
      verifiedDualTier: verifiedDualTier ?? this.verifiedDualTier,
      dryRunPassed: dryRunPassed ?? this.dryRunPassed,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (deviceModel.present) {
      map['device_model'] = Variable<String>(deviceModel.value);
    }
    if (osVersion.present) {
      map['os_version'] = Variable<String>(osVersion.value);
    }
    if (appVersion.present) {
      map['app_version'] = Variable<String>(appVersion.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (verifiedDualTier.present) {
      map['verified_dual_tier'] = Variable<String>(verifiedDualTier.value);
    }
    if (dryRunPassed.present) {
      map['dry_run_passed'] = Variable<bool>(dryRunPassed.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CapabilityCachesCompanion(')
          ..write('cacheKey: $cacheKey, ')
          ..write('deviceModel: $deviceModel, ')
          ..write('osVersion: $osVersion, ')
          ..write('appVersion: $appVersion, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('verifiedDualTier: $verifiedDualTier, ')
          ..write('dryRunPassed: $dryRunPassed, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordingSessionsTable extends RecordingSessions
    with TableInfo<$RecordingSessionsTable, RecordingSession> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceSnapshotJsonMeta =
      const VerificationMeta('deviceSnapshotJson');
  @override
  late final GeneratedColumn<String> deviceSnapshotJson =
      GeneratedColumn<String>(
        'device_snapshot_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _settingsSnapshotJsonMeta =
      const VerificationMeta('settingsSnapshotJson');
  @override
  late final GeneratedColumn<String> settingsSnapshotJson =
      GeneratedColumn<String>(
        'settings_snapshot_json',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _outputsJsonMeta = const VerificationMeta(
    'outputsJson',
  );
  @override
  late final GeneratedColumn<String> outputsJson = GeneratedColumn<String>(
    'outputs_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cropPathJsonMeta = const VerificationMeta(
    'cropPathJson',
  );
  @override
  late final GeneratedColumn<String> cropPathJson = GeneratedColumn<String>(
    'crop_path_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lookParamsJsonMeta = const VerificationMeta(
    'lookParamsJson',
  );
  @override
  late final GeneratedColumn<String> lookParamsJson = GeneratedColumn<String>(
    'look_params_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lutPathMeta = const VerificationMeta(
    'lutPath',
  );
  @override
  late final GeneratedColumn<String> lutPath = GeneratedColumn<String>(
    'lut_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    createdAt,
    deviceSnapshotJson,
    settingsSnapshotJson,
    outputsJson,
    cropPathJson,
    lookParamsJson,
    lutPath,
    status,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recording_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordingSession> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('device_snapshot_json')) {
      context.handle(
        _deviceSnapshotJsonMeta,
        deviceSnapshotJson.isAcceptableOrUnknown(
          data['device_snapshot_json']!,
          _deviceSnapshotJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_deviceSnapshotJsonMeta);
    }
    if (data.containsKey('settings_snapshot_json')) {
      context.handle(
        _settingsSnapshotJsonMeta,
        settingsSnapshotJson.isAcceptableOrUnknown(
          data['settings_snapshot_json']!,
          _settingsSnapshotJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_settingsSnapshotJsonMeta);
    }
    if (data.containsKey('outputs_json')) {
      context.handle(
        _outputsJsonMeta,
        outputsJson.isAcceptableOrUnknown(
          data['outputs_json']!,
          _outputsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_outputsJsonMeta);
    }
    if (data.containsKey('crop_path_json')) {
      context.handle(
        _cropPathJsonMeta,
        cropPathJson.isAcceptableOrUnknown(
          data['crop_path_json']!,
          _cropPathJsonMeta,
        ),
      );
    }
    if (data.containsKey('look_params_json')) {
      context.handle(
        _lookParamsJsonMeta,
        lookParamsJson.isAcceptableOrUnknown(
          data['look_params_json']!,
          _lookParamsJsonMeta,
        ),
      );
    }
    if (data.containsKey('lut_path')) {
      context.handle(
        _lutPathMeta,
        lutPath.isAcceptableOrUnknown(data['lut_path']!, _lutPathMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordingSession map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordingSession(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      deviceSnapshotJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_snapshot_json'],
      )!,
      settingsSnapshotJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}settings_snapshot_json'],
      )!,
      outputsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}outputs_json'],
      )!,
      cropPathJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}crop_path_json'],
      ),
      lookParamsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}look_params_json'],
      ),
      lutPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lut_path'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
    );
  }

  @override
  $RecordingSessionsTable createAlias(String alias) {
    return $RecordingSessionsTable(attachedDatabase, alias);
  }
}

class RecordingSession extends DataClass
    implements Insertable<RecordingSession> {
  final String id;
  final String? title;
  final DateTime createdAt;
  final String deviceSnapshotJson;
  final String settingsSnapshotJson;
  final String outputsJson;
  final String? cropPathJson;
  final String? lookParamsJson;
  final String? lutPath;
  final String status;
  const RecordingSession({
    required this.id,
    this.title,
    required this.createdAt,
    required this.deviceSnapshotJson,
    required this.settingsSnapshotJson,
    required this.outputsJson,
    this.cropPathJson,
    this.lookParamsJson,
    this.lutPath,
    required this.status,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['device_snapshot_json'] = Variable<String>(deviceSnapshotJson);
    map['settings_snapshot_json'] = Variable<String>(settingsSnapshotJson);
    map['outputs_json'] = Variable<String>(outputsJson);
    if (!nullToAbsent || cropPathJson != null) {
      map['crop_path_json'] = Variable<String>(cropPathJson);
    }
    if (!nullToAbsent || lookParamsJson != null) {
      map['look_params_json'] = Variable<String>(lookParamsJson);
    }
    if (!nullToAbsent || lutPath != null) {
      map['lut_path'] = Variable<String>(lutPath);
    }
    map['status'] = Variable<String>(status);
    return map;
  }

  RecordingSessionsCompanion toCompanion(bool nullToAbsent) {
    return RecordingSessionsCompanion(
      id: Value(id),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      createdAt: Value(createdAt),
      deviceSnapshotJson: Value(deviceSnapshotJson),
      settingsSnapshotJson: Value(settingsSnapshotJson),
      outputsJson: Value(outputsJson),
      cropPathJson: cropPathJson == null && nullToAbsent
          ? const Value.absent()
          : Value(cropPathJson),
      lookParamsJson: lookParamsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(lookParamsJson),
      lutPath: lutPath == null && nullToAbsent
          ? const Value.absent()
          : Value(lutPath),
      status: Value(status),
    );
  }

  factory RecordingSession.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordingSession(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String?>(json['title']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      deviceSnapshotJson: serializer.fromJson<String>(
        json['deviceSnapshotJson'],
      ),
      settingsSnapshotJson: serializer.fromJson<String>(
        json['settingsSnapshotJson'],
      ),
      outputsJson: serializer.fromJson<String>(json['outputsJson']),
      cropPathJson: serializer.fromJson<String?>(json['cropPathJson']),
      lookParamsJson: serializer.fromJson<String?>(json['lookParamsJson']),
      lutPath: serializer.fromJson<String?>(json['lutPath']),
      status: serializer.fromJson<String>(json['status']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String?>(title),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'deviceSnapshotJson': serializer.toJson<String>(deviceSnapshotJson),
      'settingsSnapshotJson': serializer.toJson<String>(settingsSnapshotJson),
      'outputsJson': serializer.toJson<String>(outputsJson),
      'cropPathJson': serializer.toJson<String?>(cropPathJson),
      'lookParamsJson': serializer.toJson<String?>(lookParamsJson),
      'lutPath': serializer.toJson<String?>(lutPath),
      'status': serializer.toJson<String>(status),
    };
  }

  RecordingSession copyWith({
    String? id,
    Value<String?> title = const Value.absent(),
    DateTime? createdAt,
    String? deviceSnapshotJson,
    String? settingsSnapshotJson,
    String? outputsJson,
    Value<String?> cropPathJson = const Value.absent(),
    Value<String?> lookParamsJson = const Value.absent(),
    Value<String?> lutPath = const Value.absent(),
    String? status,
  }) => RecordingSession(
    id: id ?? this.id,
    title: title.present ? title.value : this.title,
    createdAt: createdAt ?? this.createdAt,
    deviceSnapshotJson: deviceSnapshotJson ?? this.deviceSnapshotJson,
    settingsSnapshotJson: settingsSnapshotJson ?? this.settingsSnapshotJson,
    outputsJson: outputsJson ?? this.outputsJson,
    cropPathJson: cropPathJson.present ? cropPathJson.value : this.cropPathJson,
    lookParamsJson: lookParamsJson.present
        ? lookParamsJson.value
        : this.lookParamsJson,
    lutPath: lutPath.present ? lutPath.value : this.lutPath,
    status: status ?? this.status,
  );
  RecordingSession copyWithCompanion(RecordingSessionsCompanion data) {
    return RecordingSession(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      deviceSnapshotJson: data.deviceSnapshotJson.present
          ? data.deviceSnapshotJson.value
          : this.deviceSnapshotJson,
      settingsSnapshotJson: data.settingsSnapshotJson.present
          ? data.settingsSnapshotJson.value
          : this.settingsSnapshotJson,
      outputsJson: data.outputsJson.present
          ? data.outputsJson.value
          : this.outputsJson,
      cropPathJson: data.cropPathJson.present
          ? data.cropPathJson.value
          : this.cropPathJson,
      lookParamsJson: data.lookParamsJson.present
          ? data.lookParamsJson.value
          : this.lookParamsJson,
      lutPath: data.lutPath.present ? data.lutPath.value : this.lutPath,
      status: data.status.present ? data.status.value : this.status,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordingSession(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('createdAt: $createdAt, ')
          ..write('deviceSnapshotJson: $deviceSnapshotJson, ')
          ..write('settingsSnapshotJson: $settingsSnapshotJson, ')
          ..write('outputsJson: $outputsJson, ')
          ..write('cropPathJson: $cropPathJson, ')
          ..write('lookParamsJson: $lookParamsJson, ')
          ..write('lutPath: $lutPath, ')
          ..write('status: $status')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    createdAt,
    deviceSnapshotJson,
    settingsSnapshotJson,
    outputsJson,
    cropPathJson,
    lookParamsJson,
    lutPath,
    status,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordingSession &&
          other.id == this.id &&
          other.title == this.title &&
          other.createdAt == this.createdAt &&
          other.deviceSnapshotJson == this.deviceSnapshotJson &&
          other.settingsSnapshotJson == this.settingsSnapshotJson &&
          other.outputsJson == this.outputsJson &&
          other.cropPathJson == this.cropPathJson &&
          other.lookParamsJson == this.lookParamsJson &&
          other.lutPath == this.lutPath &&
          other.status == this.status);
}

class RecordingSessionsCompanion extends UpdateCompanion<RecordingSession> {
  final Value<String> id;
  final Value<String?> title;
  final Value<DateTime> createdAt;
  final Value<String> deviceSnapshotJson;
  final Value<String> settingsSnapshotJson;
  final Value<String> outputsJson;
  final Value<String?> cropPathJson;
  final Value<String?> lookParamsJson;
  final Value<String?> lutPath;
  final Value<String> status;
  final Value<int> rowid;
  const RecordingSessionsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.deviceSnapshotJson = const Value.absent(),
    this.settingsSnapshotJson = const Value.absent(),
    this.outputsJson = const Value.absent(),
    this.cropPathJson = const Value.absent(),
    this.lookParamsJson = const Value.absent(),
    this.lutPath = const Value.absent(),
    this.status = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingSessionsCompanion.insert({
    required String id,
    this.title = const Value.absent(),
    required DateTime createdAt,
    required String deviceSnapshotJson,
    required String settingsSnapshotJson,
    required String outputsJson,
    this.cropPathJson = const Value.absent(),
    this.lookParamsJson = const Value.absent(),
    this.lutPath = const Value.absent(),
    required String status,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAt = Value(createdAt),
       deviceSnapshotJson = Value(deviceSnapshotJson),
       settingsSnapshotJson = Value(settingsSnapshotJson),
       outputsJson = Value(outputsJson),
       status = Value(status);
  static Insertable<RecordingSession> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<DateTime>? createdAt,
    Expression<String>? deviceSnapshotJson,
    Expression<String>? settingsSnapshotJson,
    Expression<String>? outputsJson,
    Expression<String>? cropPathJson,
    Expression<String>? lookParamsJson,
    Expression<String>? lutPath,
    Expression<String>? status,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (createdAt != null) 'created_at': createdAt,
      if (deviceSnapshotJson != null)
        'device_snapshot_json': deviceSnapshotJson,
      if (settingsSnapshotJson != null)
        'settings_snapshot_json': settingsSnapshotJson,
      if (outputsJson != null) 'outputs_json': outputsJson,
      if (cropPathJson != null) 'crop_path_json': cropPathJson,
      if (lookParamsJson != null) 'look_params_json': lookParamsJson,
      if (lutPath != null) 'lut_path': lutPath,
      if (status != null) 'status': status,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingSessionsCompanion copyWith({
    Value<String>? id,
    Value<String?>? title,
    Value<DateTime>? createdAt,
    Value<String>? deviceSnapshotJson,
    Value<String>? settingsSnapshotJson,
    Value<String>? outputsJson,
    Value<String?>? cropPathJson,
    Value<String?>? lookParamsJson,
    Value<String?>? lutPath,
    Value<String>? status,
    Value<int>? rowid,
  }) {
    return RecordingSessionsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      deviceSnapshotJson: deviceSnapshotJson ?? this.deviceSnapshotJson,
      settingsSnapshotJson: settingsSnapshotJson ?? this.settingsSnapshotJson,
      outputsJson: outputsJson ?? this.outputsJson,
      cropPathJson: cropPathJson ?? this.cropPathJson,
      lookParamsJson: lookParamsJson ?? this.lookParamsJson,
      lutPath: lutPath ?? this.lutPath,
      status: status ?? this.status,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (deviceSnapshotJson.present) {
      map['device_snapshot_json'] = Variable<String>(deviceSnapshotJson.value);
    }
    if (settingsSnapshotJson.present) {
      map['settings_snapshot_json'] = Variable<String>(
        settingsSnapshotJson.value,
      );
    }
    if (outputsJson.present) {
      map['outputs_json'] = Variable<String>(outputsJson.value);
    }
    if (cropPathJson.present) {
      map['crop_path_json'] = Variable<String>(cropPathJson.value);
    }
    if (lookParamsJson.present) {
      map['look_params_json'] = Variable<String>(lookParamsJson.value);
    }
    if (lutPath.present) {
      map['lut_path'] = Variable<String>(lutPath.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingSessionsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('createdAt: $createdAt, ')
          ..write('deviceSnapshotJson: $deviceSnapshotJson, ')
          ..write('settingsSnapshotJson: $settingsSnapshotJson, ')
          ..write('outputsJson: $outputsJson, ')
          ..write('cropPathJson: $cropPathJson, ')
          ..write('lookParamsJson: $lookParamsJson, ')
          ..write('lutPath: $lutPath, ')
          ..write('status: $status, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ColorPresetsTable extends ColorPresets
    with TableInfo<$ColorPresetsTable, ColorPreset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ColorPresetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _paramsJsonMeta = const VerificationMeta(
    'paramsJson',
  );
  @override
  late final GeneratedColumn<String> paramsJson = GeneratedColumn<String>(
    'params_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lutPathMeta = const VerificationMeta(
    'lutPath',
  );
  @override
  late final GeneratedColumn<String> lutPath = GeneratedColumn<String>(
    'lut_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    paramsJson,
    lutPath,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'color_presets';
  @override
  VerificationContext validateIntegrity(
    Insertable<ColorPreset> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('params_json')) {
      context.handle(
        _paramsJsonMeta,
        paramsJson.isAcceptableOrUnknown(data['params_json']!, _paramsJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_paramsJsonMeta);
    }
    if (data.containsKey('lut_path')) {
      context.handle(
        _lutPathMeta,
        lutPath.isAcceptableOrUnknown(data['lut_path']!, _lutPathMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ColorPreset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ColorPreset(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      paramsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}params_json'],
      )!,
      lutPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lut_path'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ColorPresetsTable createAlias(String alias) {
    return $ColorPresetsTable(attachedDatabase, alias);
  }
}

class ColorPreset extends DataClass implements Insertable<ColorPreset> {
  final String id;
  final String name;
  final String paramsJson;
  final String? lutPath;
  final DateTime createdAt;
  const ColorPreset({
    required this.id,
    required this.name,
    required this.paramsJson,
    this.lutPath,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['params_json'] = Variable<String>(paramsJson);
    if (!nullToAbsent || lutPath != null) {
      map['lut_path'] = Variable<String>(lutPath);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ColorPresetsCompanion toCompanion(bool nullToAbsent) {
    return ColorPresetsCompanion(
      id: Value(id),
      name: Value(name),
      paramsJson: Value(paramsJson),
      lutPath: lutPath == null && nullToAbsent
          ? const Value.absent()
          : Value(lutPath),
      createdAt: Value(createdAt),
    );
  }

  factory ColorPreset.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ColorPreset(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      paramsJson: serializer.fromJson<String>(json['paramsJson']),
      lutPath: serializer.fromJson<String?>(json['lutPath']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'paramsJson': serializer.toJson<String>(paramsJson),
      'lutPath': serializer.toJson<String?>(lutPath),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  ColorPreset copyWith({
    String? id,
    String? name,
    String? paramsJson,
    Value<String?> lutPath = const Value.absent(),
    DateTime? createdAt,
  }) => ColorPreset(
    id: id ?? this.id,
    name: name ?? this.name,
    paramsJson: paramsJson ?? this.paramsJson,
    lutPath: lutPath.present ? lutPath.value : this.lutPath,
    createdAt: createdAt ?? this.createdAt,
  );
  ColorPreset copyWithCompanion(ColorPresetsCompanion data) {
    return ColorPreset(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      paramsJson: data.paramsJson.present
          ? data.paramsJson.value
          : this.paramsJson,
      lutPath: data.lutPath.present ? data.lutPath.value : this.lutPath,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ColorPreset(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('lutPath: $lutPath, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, paramsJson, lutPath, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ColorPreset &&
          other.id == this.id &&
          other.name == this.name &&
          other.paramsJson == this.paramsJson &&
          other.lutPath == this.lutPath &&
          other.createdAt == this.createdAt);
}

class ColorPresetsCompanion extends UpdateCompanion<ColorPreset> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> paramsJson;
  final Value<String?> lutPath;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const ColorPresetsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.paramsJson = const Value.absent(),
    this.lutPath = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ColorPresetsCompanion.insert({
    required String id,
    required String name,
    required String paramsJson,
    this.lutPath = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       paramsJson = Value(paramsJson),
       createdAt = Value(createdAt);
  static Insertable<ColorPreset> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? paramsJson,
    Expression<String>? lutPath,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (paramsJson != null) 'params_json': paramsJson,
      if (lutPath != null) 'lut_path': lutPath,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ColorPresetsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? paramsJson,
    Value<String?>? lutPath,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return ColorPresetsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      paramsJson: paramsJson ?? this.paramsJson,
      lutPath: lutPath ?? this.lutPath,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (paramsJson.present) {
      map['params_json'] = Variable<String>(paramsJson.value);
    }
    if (lutPath.present) {
      map['lut_path'] = Variable<String>(lutPath.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ColorPresetsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('paramsJson: $paramsJson, ')
          ..write('lutPath: $lutPath, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecordingPresetsTable extends RecordingPresets
    with TableInfo<$RecordingPresetsTable, RecordingPreset> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingPresetsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _configJsonMeta = const VerificationMeta(
    'configJson',
  );
  @override
  late final GeneratedColumn<String> configJson = GeneratedColumn<String>(
    'config_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, configJson, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recording_presets';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecordingPreset> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('config_json')) {
      context.handle(
        _configJsonMeta,
        configJson.isAcceptableOrUnknown(data['config_json']!, _configJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_configJsonMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecordingPreset map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecordingPreset(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      configJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config_json'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $RecordingPresetsTable createAlias(String alias) {
    return $RecordingPresetsTable(attachedDatabase, alias);
  }
}

class RecordingPreset extends DataClass implements Insertable<RecordingPreset> {
  final String id;
  final String name;
  final String configJson;
  final DateTime createdAt;
  const RecordingPreset({
    required this.id,
    required this.name,
    required this.configJson,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['config_json'] = Variable<String>(configJson);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  RecordingPresetsCompanion toCompanion(bool nullToAbsent) {
    return RecordingPresetsCompanion(
      id: Value(id),
      name: Value(name),
      configJson: Value(configJson),
      createdAt: Value(createdAt),
    );
  }

  factory RecordingPreset.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecordingPreset(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      configJson: serializer.fromJson<String>(json['configJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'configJson': serializer.toJson<String>(configJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  RecordingPreset copyWith({
    String? id,
    String? name,
    String? configJson,
    DateTime? createdAt,
  }) => RecordingPreset(
    id: id ?? this.id,
    name: name ?? this.name,
    configJson: configJson ?? this.configJson,
    createdAt: createdAt ?? this.createdAt,
  );
  RecordingPreset copyWithCompanion(RecordingPresetsCompanion data) {
    return RecordingPreset(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      configJson: data.configJson.present
          ? data.configJson.value
          : this.configJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecordingPreset(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('configJson: $configJson, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, configJson, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecordingPreset &&
          other.id == this.id &&
          other.name == this.name &&
          other.configJson == this.configJson &&
          other.createdAt == this.createdAt);
}

class RecordingPresetsCompanion extends UpdateCompanion<RecordingPreset> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> configJson;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const RecordingPresetsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.configJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecordingPresetsCompanion.insert({
    required String id,
    required String name,
    required String configJson,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       configJson = Value(configJson),
       createdAt = Value(createdAt);
  static Insertable<RecordingPreset> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? configJson,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (configJson != null) 'config_json': configJson,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecordingPresetsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? configJson,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return RecordingPresetsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      configJson: configJson ?? this.configJson,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (configJson.present) {
      map['config_json'] = Variable<String>(configJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingPresetsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('configJson: $configJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CapabilityCachesTable capabilityCaches = $CapabilityCachesTable(
    this,
  );
  late final $RecordingSessionsTable recordingSessions =
      $RecordingSessionsTable(this);
  late final $ColorPresetsTable colorPresets = $ColorPresetsTable(this);
  late final $RecordingPresetsTable recordingPresets = $RecordingPresetsTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    capabilityCaches,
    recordingSessions,
    colorPresets,
    recordingPresets,
  ];
}

typedef $$CapabilityCachesTableCreateCompanionBuilder =
    CapabilityCachesCompanion Function({
      required String cacheKey,
      required String deviceModel,
      required String osVersion,
      required String appVersion,
      required String payloadJson,
      required String verifiedDualTier,
      Value<bool> dryRunPassed,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$CapabilityCachesTableUpdateCompanionBuilder =
    CapabilityCachesCompanion Function({
      Value<String> cacheKey,
      Value<String> deviceModel,
      Value<String> osVersion,
      Value<String> appVersion,
      Value<String> payloadJson,
      Value<String> verifiedDualTier,
      Value<bool> dryRunPassed,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$CapabilityCachesTableFilterComposer
    extends Composer<_$AppDatabase, $CapabilityCachesTable> {
  $$CapabilityCachesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceModel => $composableBuilder(
    column: $table.deviceModel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get osVersion => $composableBuilder(
    column: $table.osVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get appVersion => $composableBuilder(
    column: $table.appVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get verifiedDualTier => $composableBuilder(
    column: $table.verifiedDualTier,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get dryRunPassed => $composableBuilder(
    column: $table.dryRunPassed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CapabilityCachesTableOrderingComposer
    extends Composer<_$AppDatabase, $CapabilityCachesTable> {
  $$CapabilityCachesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceModel => $composableBuilder(
    column: $table.deviceModel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get osVersion => $composableBuilder(
    column: $table.osVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get appVersion => $composableBuilder(
    column: $table.appVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get verifiedDualTier => $composableBuilder(
    column: $table.verifiedDualTier,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get dryRunPassed => $composableBuilder(
    column: $table.dryRunPassed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CapabilityCachesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CapabilityCachesTable> {
  $$CapabilityCachesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get deviceModel => $composableBuilder(
    column: $table.deviceModel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get osVersion =>
      $composableBuilder(column: $table.osVersion, builder: (column) => column);

  GeneratedColumn<String> get appVersion => $composableBuilder(
    column: $table.appVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get verifiedDualTier => $composableBuilder(
    column: $table.verifiedDualTier,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get dryRunPassed => $composableBuilder(
    column: $table.dryRunPassed,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$CapabilityCachesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CapabilityCachesTable,
          CapabilityCache,
          $$CapabilityCachesTableFilterComposer,
          $$CapabilityCachesTableOrderingComposer,
          $$CapabilityCachesTableAnnotationComposer,
          $$CapabilityCachesTableCreateCompanionBuilder,
          $$CapabilityCachesTableUpdateCompanionBuilder,
          (
            CapabilityCache,
            BaseReferences<
              _$AppDatabase,
              $CapabilityCachesTable,
              CapabilityCache
            >,
          ),
          CapabilityCache,
          PrefetchHooks Function()
        > {
  $$CapabilityCachesTableTableManager(
    _$AppDatabase db,
    $CapabilityCachesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CapabilityCachesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CapabilityCachesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CapabilityCachesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> cacheKey = const Value.absent(),
                Value<String> deviceModel = const Value.absent(),
                Value<String> osVersion = const Value.absent(),
                Value<String> appVersion = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> verifiedDualTier = const Value.absent(),
                Value<bool> dryRunPassed = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CapabilityCachesCompanion(
                cacheKey: cacheKey,
                deviceModel: deviceModel,
                osVersion: osVersion,
                appVersion: appVersion,
                payloadJson: payloadJson,
                verifiedDualTier: verifiedDualTier,
                dryRunPassed: dryRunPassed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String cacheKey,
                required String deviceModel,
                required String osVersion,
                required String appVersion,
                required String payloadJson,
                required String verifiedDualTier,
                Value<bool> dryRunPassed = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => CapabilityCachesCompanion.insert(
                cacheKey: cacheKey,
                deviceModel: deviceModel,
                osVersion: osVersion,
                appVersion: appVersion,
                payloadJson: payloadJson,
                verifiedDualTier: verifiedDualTier,
                dryRunPassed: dryRunPassed,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CapabilityCachesTable, CapabilityCache>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $CapabilityCachesTable,
                    CapabilityCache
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CapabilityCachesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CapabilityCachesTable,
      CapabilityCache,
      $$CapabilityCachesTableFilterComposer,
      $$CapabilityCachesTableOrderingComposer,
      $$CapabilityCachesTableAnnotationComposer,
      $$CapabilityCachesTableCreateCompanionBuilder,
      $$CapabilityCachesTableUpdateCompanionBuilder,
      (
        CapabilityCache,
        BaseReferences<_$AppDatabase, $CapabilityCachesTable, CapabilityCache>,
      ),
      CapabilityCache,
      PrefetchHooks Function()
    >;
typedef $$RecordingSessionsTableCreateCompanionBuilder =
    RecordingSessionsCompanion Function({
      required String id,
      Value<String?> title,
      required DateTime createdAt,
      required String deviceSnapshotJson,
      required String settingsSnapshotJson,
      required String outputsJson,
      Value<String?> cropPathJson,
      Value<String?> lookParamsJson,
      Value<String?> lutPath,
      required String status,
      Value<int> rowid,
    });
typedef $$RecordingSessionsTableUpdateCompanionBuilder =
    RecordingSessionsCompanion Function({
      Value<String> id,
      Value<String?> title,
      Value<DateTime> createdAt,
      Value<String> deviceSnapshotJson,
      Value<String> settingsSnapshotJson,
      Value<String> outputsJson,
      Value<String?> cropPathJson,
      Value<String?> lookParamsJson,
      Value<String?> lutPath,
      Value<String> status,
      Value<int> rowid,
    });

class $$RecordingSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordingSessionsTable> {
  $$RecordingSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceSnapshotJson => $composableBuilder(
    column: $table.deviceSnapshotJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get settingsSnapshotJson => $composableBuilder(
    column: $table.settingsSnapshotJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get outputsJson => $composableBuilder(
    column: $table.outputsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cropPathJson => $composableBuilder(
    column: $table.cropPathJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lookParamsJson => $composableBuilder(
    column: $table.lookParamsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lutPath => $composableBuilder(
    column: $table.lutPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecordingSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordingSessionsTable> {
  $$RecordingSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceSnapshotJson => $composableBuilder(
    column: $table.deviceSnapshotJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get settingsSnapshotJson => $composableBuilder(
    column: $table.settingsSnapshotJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get outputsJson => $composableBuilder(
    column: $table.outputsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cropPathJson => $composableBuilder(
    column: $table.cropPathJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lookParamsJson => $composableBuilder(
    column: $table.lookParamsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lutPath => $composableBuilder(
    column: $table.lutPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordingSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordingSessionsTable> {
  $$RecordingSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get deviceSnapshotJson => $composableBuilder(
    column: $table.deviceSnapshotJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get settingsSnapshotJson => $composableBuilder(
    column: $table.settingsSnapshotJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get outputsJson => $composableBuilder(
    column: $table.outputsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get cropPathJson => $composableBuilder(
    column: $table.cropPathJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lookParamsJson => $composableBuilder(
    column: $table.lookParamsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lutPath =>
      $composableBuilder(column: $table.lutPath, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);
}

class $$RecordingSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordingSessionsTable,
          RecordingSession,
          $$RecordingSessionsTableFilterComposer,
          $$RecordingSessionsTableOrderingComposer,
          $$RecordingSessionsTableAnnotationComposer,
          $$RecordingSessionsTableCreateCompanionBuilder,
          $$RecordingSessionsTableUpdateCompanionBuilder,
          (
            RecordingSession,
            BaseReferences<
              _$AppDatabase,
              $RecordingSessionsTable,
              RecordingSession
            >,
          ),
          RecordingSession,
          PrefetchHooks Function()
        > {
  $$RecordingSessionsTableTableManager(
    _$AppDatabase db,
    $RecordingSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingSessionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> deviceSnapshotJson = const Value.absent(),
                Value<String> settingsSnapshotJson = const Value.absent(),
                Value<String> outputsJson = const Value.absent(),
                Value<String?> cropPathJson = const Value.absent(),
                Value<String?> lookParamsJson = const Value.absent(),
                Value<String?> lutPath = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingSessionsCompanion(
                id: id,
                title: title,
                createdAt: createdAt,
                deviceSnapshotJson: deviceSnapshotJson,
                settingsSnapshotJson: settingsSnapshotJson,
                outputsJson: outputsJson,
                cropPathJson: cropPathJson,
                lookParamsJson: lookParamsJson,
                lutPath: lutPath,
                status: status,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> title = const Value.absent(),
                required DateTime createdAt,
                required String deviceSnapshotJson,
                required String settingsSnapshotJson,
                required String outputsJson,
                Value<String?> cropPathJson = const Value.absent(),
                Value<String?> lookParamsJson = const Value.absent(),
                Value<String?> lutPath = const Value.absent(),
                required String status,
                Value<int> rowid = const Value.absent(),
              }) => RecordingSessionsCompanion.insert(
                id: id,
                title: title,
                createdAt: createdAt,
                deviceSnapshotJson: deviceSnapshotJson,
                settingsSnapshotJson: settingsSnapshotJson,
                outputsJson: outputsJson,
                cropPathJson: cropPathJson,
                lookParamsJson: lookParamsJson,
                lutPath: lutPath,
                status: status,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordingSessionsTable, RecordingSession>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecordingSessionsTable,
                    RecordingSession
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecordingSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordingSessionsTable,
      RecordingSession,
      $$RecordingSessionsTableFilterComposer,
      $$RecordingSessionsTableOrderingComposer,
      $$RecordingSessionsTableAnnotationComposer,
      $$RecordingSessionsTableCreateCompanionBuilder,
      $$RecordingSessionsTableUpdateCompanionBuilder,
      (
        RecordingSession,
        BaseReferences<
          _$AppDatabase,
          $RecordingSessionsTable,
          RecordingSession
        >,
      ),
      RecordingSession,
      PrefetchHooks Function()
    >;
typedef $$ColorPresetsTableCreateCompanionBuilder =
    ColorPresetsCompanion Function({
      required String id,
      required String name,
      required String paramsJson,
      Value<String?> lutPath,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$ColorPresetsTableUpdateCompanionBuilder =
    ColorPresetsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> paramsJson,
      Value<String?> lutPath,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$ColorPresetsTableFilterComposer
    extends Composer<_$AppDatabase, $ColorPresetsTable> {
  $$ColorPresetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lutPath => $composableBuilder(
    column: $table.lutPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ColorPresetsTableOrderingComposer
    extends Composer<_$AppDatabase, $ColorPresetsTable> {
  $$ColorPresetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lutPath => $composableBuilder(
    column: $table.lutPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ColorPresetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ColorPresetsTable> {
  $$ColorPresetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get paramsJson => $composableBuilder(
    column: $table.paramsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lutPath =>
      $composableBuilder(column: $table.lutPath, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ColorPresetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ColorPresetsTable,
          ColorPreset,
          $$ColorPresetsTableFilterComposer,
          $$ColorPresetsTableOrderingComposer,
          $$ColorPresetsTableAnnotationComposer,
          $$ColorPresetsTableCreateCompanionBuilder,
          $$ColorPresetsTableUpdateCompanionBuilder,
          (
            ColorPreset,
            BaseReferences<_$AppDatabase, $ColorPresetsTable, ColorPreset>,
          ),
          ColorPreset,
          PrefetchHooks Function()
        > {
  $$ColorPresetsTableTableManager(_$AppDatabase db, $ColorPresetsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ColorPresetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ColorPresetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ColorPresetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> paramsJson = const Value.absent(),
                Value<String?> lutPath = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ColorPresetsCompanion(
                id: id,
                name: name,
                paramsJson: paramsJson,
                lutPath: lutPath,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String paramsJson,
                Value<String?> lutPath = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ColorPresetsCompanion.insert(
                id: id,
                name: name,
                paramsJson: paramsJson,
                lutPath: lutPath,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ColorPresetsTable, ColorPreset>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ColorPresetsTable,
                    ColorPreset
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ColorPresetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ColorPresetsTable,
      ColorPreset,
      $$ColorPresetsTableFilterComposer,
      $$ColorPresetsTableOrderingComposer,
      $$ColorPresetsTableAnnotationComposer,
      $$ColorPresetsTableCreateCompanionBuilder,
      $$ColorPresetsTableUpdateCompanionBuilder,
      (
        ColorPreset,
        BaseReferences<_$AppDatabase, $ColorPresetsTable, ColorPreset>,
      ),
      ColorPreset,
      PrefetchHooks Function()
    >;
typedef $$RecordingPresetsTableCreateCompanionBuilder =
    RecordingPresetsCompanion Function({
      required String id,
      required String name,
      required String configJson,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$RecordingPresetsTableUpdateCompanionBuilder =
    RecordingPresetsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> configJson,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$RecordingPresetsTableFilterComposer
    extends Composer<_$AppDatabase, $RecordingPresetsTable> {
  $$RecordingPresetsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecordingPresetsTableOrderingComposer
    extends Composer<_$AppDatabase, $RecordingPresetsTable> {
  $$RecordingPresetsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordingPresetsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecordingPresetsTable> {
  $$RecordingPresetsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$RecordingPresetsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecordingPresetsTable,
          RecordingPreset,
          $$RecordingPresetsTableFilterComposer,
          $$RecordingPresetsTableOrderingComposer,
          $$RecordingPresetsTableAnnotationComposer,
          $$RecordingPresetsTableCreateCompanionBuilder,
          $$RecordingPresetsTableUpdateCompanionBuilder,
          (
            RecordingPreset,
            BaseReferences<
              _$AppDatabase,
              $RecordingPresetsTable,
              RecordingPreset
            >,
          ),
          RecordingPreset,
          PrefetchHooks Function()
        > {
  $$RecordingPresetsTableTableManager(
    _$AppDatabase db,
    $RecordingPresetsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingPresetsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingPresetsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingPresetsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> configJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecordingPresetsCompanion(
                id: id,
                name: name,
                configJson: configJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String configJson,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => RecordingPresetsCompanion.insert(
                id: id,
                name: name,
                configJson: configJson,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordingPresetsTable, RecordingPreset>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecordingPresetsTable,
                    RecordingPreset
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecordingPresetsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecordingPresetsTable,
      RecordingPreset,
      $$RecordingPresetsTableFilterComposer,
      $$RecordingPresetsTableOrderingComposer,
      $$RecordingPresetsTableAnnotationComposer,
      $$RecordingPresetsTableCreateCompanionBuilder,
      $$RecordingPresetsTableUpdateCompanionBuilder,
      (
        RecordingPreset,
        BaseReferences<_$AppDatabase, $RecordingPresetsTable, RecordingPreset>,
      ),
      RecordingPreset,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CapabilityCachesTableTableManager get capabilityCaches =>
      $$CapabilityCachesTableTableManager(_db, _db.capabilityCaches);
  $$RecordingSessionsTableTableManager get recordingSessions =>
      $$RecordingSessionsTableTableManager(_db, _db.recordingSessions);
  $$ColorPresetsTableTableManager get colorPresets =>
      $$ColorPresetsTableTableManager(_db, _db.colorPresets);
  $$RecordingPresetsTableTableManager get recordingPresets =>
      $$RecordingPresetsTableTableManager(_db, _db.recordingPresets);
}
