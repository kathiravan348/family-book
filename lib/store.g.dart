// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'store.dart';

// ignore_for_file: type=lint
class $SavedRecordsTable extends SavedRecords with TableInfo<$SavedRecordsTable, SavedRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SavedRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tabMeta = const VerificationMeta('tab');
  @override
  late final GeneratedColumn<String> tab = GeneratedColumn<String>(
    'tab',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<int> at = GeneratedColumn<int>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _byMeta = const VerificationMeta('by');
  @override
  late final GeneratedColumn<String> by = GeneratedColumn<String>(
    'by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _removedMeta = const VerificationMeta('removed');
  @override
  late final GeneratedColumn<bool> removed = GeneratedColumn<bool>(
    'removed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("removed" IN (0, 1))'),
  );
  static const VerificationMeta _sentMeta = const VerificationMeta('sent');
  @override
  late final GeneratedColumn<bool> sent = GeneratedColumn<bool>(
    'sent',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('CHECK ("sent" IN (0, 1))'),
  );
  @override
  List<GeneratedColumn> get $columns => [id, tab, data, at, by, removed, sent];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'saved_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<SavedRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('tab')) {
      context.handle(_tabMeta, tab.isAcceptableOrUnknown(data['tab']!, _tabMeta));
    } else if (isInserting) {
      context.missing(_tabMeta);
    }
    if (data.containsKey('data')) {
      context.handle(_dataMeta, this.data.isAcceptableOrUnknown(data['data']!, _dataMeta));
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('by')) {
      context.handle(_byMeta, by.isAcceptableOrUnknown(data['by']!, _byMeta));
    } else if (isInserting) {
      context.missing(_byMeta);
    }
    if (data.containsKey('removed')) {
      context.handle(_removedMeta, removed.isAcceptableOrUnknown(data['removed']!, _removedMeta));
    } else if (isInserting) {
      context.missing(_removedMeta);
    }
    if (data.containsKey('sent')) {
      context.handle(_sentMeta, sent.isAcceptableOrUnknown(data['sent']!, _sentMeta));
    } else if (isInserting) {
      context.missing(_sentMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {tab, id};
  @override
  SavedRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SavedRecord(
      id: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      tab: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}tab'])!,
      data: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}data'])!,
      at: attachedDatabase.typeMapping.read(DriftSqlType.int, data['${effectivePrefix}at'])!,
      by: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}by'])!,
      removed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}removed'],
      )!,
      sent: attachedDatabase.typeMapping.read(DriftSqlType.bool, data['${effectivePrefix}sent'])!,
    );
  }

  @override
  $SavedRecordsTable createAlias(String alias) {
    return $SavedRecordsTable(attachedDatabase, alias);
  }
}

class SavedRecord extends DataClass implements Insertable<SavedRecord> {
  final String id;
  final String tab;
  final String data;
  final int at;
  final String by;
  final bool removed;
  final bool sent;
  const SavedRecord({
    required this.id,
    required this.tab,
    required this.data,
    required this.at,
    required this.by,
    required this.removed,
    required this.sent,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['tab'] = Variable<String>(tab);
    map['data'] = Variable<String>(data);
    map['at'] = Variable<int>(at);
    map['by'] = Variable<String>(by);
    map['removed'] = Variable<bool>(removed);
    map['sent'] = Variable<bool>(sent);
    return map;
  }

  SavedRecordsCompanion toCompanion(bool nullToAbsent) {
    return SavedRecordsCompanion(
      id: Value(id),
      tab: Value(tab),
      data: Value(data),
      at: Value(at),
      by: Value(by),
      removed: Value(removed),
      sent: Value(sent),
    );
  }

  factory SavedRecord.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SavedRecord(
      id: serializer.fromJson<String>(json['id']),
      tab: serializer.fromJson<String>(json['tab']),
      data: serializer.fromJson<String>(json['data']),
      at: serializer.fromJson<int>(json['at']),
      by: serializer.fromJson<String>(json['by']),
      removed: serializer.fromJson<bool>(json['removed']),
      sent: serializer.fromJson<bool>(json['sent']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'tab': serializer.toJson<String>(tab),
      'data': serializer.toJson<String>(data),
      'at': serializer.toJson<int>(at),
      'by': serializer.toJson<String>(by),
      'removed': serializer.toJson<bool>(removed),
      'sent': serializer.toJson<bool>(sent),
    };
  }

  SavedRecord copyWith({
    String? id,
    String? tab,
    String? data,
    int? at,
    String? by,
    bool? removed,
    bool? sent,
  }) => SavedRecord(
    id: id ?? this.id,
    tab: tab ?? this.tab,
    data: data ?? this.data,
    at: at ?? this.at,
    by: by ?? this.by,
    removed: removed ?? this.removed,
    sent: sent ?? this.sent,
  );
  SavedRecord copyWithCompanion(SavedRecordsCompanion data) {
    return SavedRecord(
      id: data.id.present ? data.id.value : this.id,
      tab: data.tab.present ? data.tab.value : this.tab,
      data: data.data.present ? data.data.value : this.data,
      at: data.at.present ? data.at.value : this.at,
      by: data.by.present ? data.by.value : this.by,
      removed: data.removed.present ? data.removed.value : this.removed,
      sent: data.sent.present ? data.sent.value : this.sent,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SavedRecord(')
          ..write('id: $id, ')
          ..write('tab: $tab, ')
          ..write('data: $data, ')
          ..write('at: $at, ')
          ..write('by: $by, ')
          ..write('removed: $removed, ')
          ..write('sent: $sent')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, tab, data, at, by, removed, sent);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SavedRecord &&
          other.id == this.id &&
          other.tab == this.tab &&
          other.data == this.data &&
          other.at == this.at &&
          other.by == this.by &&
          other.removed == this.removed &&
          other.sent == this.sent);
}

class SavedRecordsCompanion extends UpdateCompanion<SavedRecord> {
  final Value<String> id;
  final Value<String> tab;
  final Value<String> data;
  final Value<int> at;
  final Value<String> by;
  final Value<bool> removed;
  final Value<bool> sent;
  final Value<int> rowid;
  const SavedRecordsCompanion({
    this.id = const Value.absent(),
    this.tab = const Value.absent(),
    this.data = const Value.absent(),
    this.at = const Value.absent(),
    this.by = const Value.absent(),
    this.removed = const Value.absent(),
    this.sent = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SavedRecordsCompanion.insert({
    required String id,
    required String tab,
    required String data,
    required int at,
    required String by,
    required bool removed,
    required bool sent,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       tab = Value(tab),
       data = Value(data),
       at = Value(at),
       by = Value(by),
       removed = Value(removed),
       sent = Value(sent);
  static Insertable<SavedRecord> custom({
    Expression<String>? id,
    Expression<String>? tab,
    Expression<String>? data,
    Expression<int>? at,
    Expression<String>? by,
    Expression<bool>? removed,
    Expression<bool>? sent,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (tab != null) 'tab': tab,
      if (data != null) 'data': data,
      if (at != null) 'at': at,
      if (by != null) 'by': by,
      if (removed != null) 'removed': removed,
      if (sent != null) 'sent': sent,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SavedRecordsCompanion copyWith({
    Value<String>? id,
    Value<String>? tab,
    Value<String>? data,
    Value<int>? at,
    Value<String>? by,
    Value<bool>? removed,
    Value<bool>? sent,
    Value<int>? rowid,
  }) {
    return SavedRecordsCompanion(
      id: id ?? this.id,
      tab: tab ?? this.tab,
      data: data ?? this.data,
      at: at ?? this.at,
      by: by ?? this.by,
      removed: removed ?? this.removed,
      sent: sent ?? this.sent,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (tab.present) {
      map['tab'] = Variable<String>(tab.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    if (at.present) {
      map['at'] = Variable<int>(at.value);
    }
    if (by.present) {
      map['by'] = Variable<String>(by.value);
    }
    if (removed.present) {
      map['removed'] = Variable<bool>(removed.value);
    }
    if (sent.present) {
      map['sent'] = Variable<bool>(sent.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SavedRecordsCompanion(')
          ..write('id: $id, ')
          ..write('tab: $tab, ')
          ..write('data: $data, ')
          ..write('at: $at, ')
          ..write('by: $by, ')
          ..write('removed: $removed, ')
          ..write('sent: $sent, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SettingsTable extends Settings with TableInfo<$SettingsTable, Setting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'settings';
  @override
  VerificationContext validateIntegrity(Insertable<Setting> instance, {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(_keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(_valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Setting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Setting(
      key: attachedDatabase.typeMapping.read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $SettingsTable createAlias(String alias) {
    return $SettingsTable(attachedDatabase, alias);
  }
}

class Setting extends DataClass implements Insertable<Setting> {
  final String key;
  final String value;
  const Setting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  SettingsCompanion toCompanion(bool nullToAbsent) {
    return SettingsCompanion(key: Value(key), value: Value(value));
  }

  factory Setting.fromJson(Map<String, dynamic> json, {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Setting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  Setting copyWith({String? key, String? value}) =>
      Setting(key: key ?? this.key, value: value ?? this.value);
  Setting copyWithCompanion(SettingsCompanion data) {
    return Setting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Setting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Setting && other.key == this.key && other.value == this.value);
}

class SettingsCompanion extends UpdateCompanion<Setting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const SettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<Setting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SettingsCompanion copyWith({Value<String>? key, Value<String>? value, Value<int>? rowid}) {
    return SettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$Store extends GeneratedDatabase {
  _$Store(QueryExecutor e) : super(e);
  $StoreManager get managers => $StoreManager(this);
  late final $SavedRecordsTable savedRecords = $SavedRecordsTable(this);
  late final $SettingsTable settings = $SettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [savedRecords, settings];
}

typedef $$SavedRecordsTableCreateCompanionBuilder = SavedRecordsCompanion Function({
  required String id,
  required String tab,
  required String data,
  required int at,
  required String by,
  required bool removed,
  required bool sent,
  Value<int> rowid,
});
typedef $$SavedRecordsTableUpdateCompanionBuilder = SavedRecordsCompanion Function({
  Value<String> id,
  Value<String> tab,
  Value<String> data,
  Value<int> at,
  Value<String> by,
  Value<bool> removed,
  Value<bool> sent,
  Value<int> rowid,
});

class $$SavedRecordsTableFilterComposer extends Composer<_$Store, $SavedRecordsTable> {
  $$SavedRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tab =>
      $composableBuilder(column: $table.tab, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get by =>
      $composableBuilder(column: $table.by, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get removed =>
      $composableBuilder(column: $table.removed, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get sent =>
      $composableBuilder(column: $table.sent, builder: (column) => ColumnFilters(column));
}

class $$SavedRecordsTableOrderingComposer extends Composer<_$Store, $SavedRecordsTable> {
  $$SavedRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tab =>
      $composableBuilder(column: $table.tab, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get at =>
      $composableBuilder(column: $table.at, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get by =>
      $composableBuilder(column: $table.by, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get removed =>
      $composableBuilder(column: $table.removed, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get sent =>
      $composableBuilder(column: $table.sent, builder: (column) => ColumnOrderings(column));
}

class $$SavedRecordsTableAnnotationComposer extends Composer<_$Store, $SavedRecordsTable> {
  $$SavedRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get tab =>
      $composableBuilder(column: $table.tab, builder: (column) => column);

  GeneratedColumn<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<int> get at => $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<String> get by =>
      $composableBuilder(column: $table.by, builder: (column) => column);

  GeneratedColumn<bool> get removed =>
      $composableBuilder(column: $table.removed, builder: (column) => column);

  GeneratedColumn<bool> get sent =>
      $composableBuilder(column: $table.sent, builder: (column) => column);
}

class $$SavedRecordsTableTableManager
    extends
        RootTableManager<
          _$Store,
          $SavedRecordsTable,
          SavedRecord,
          $$SavedRecordsTableFilterComposer,
          $$SavedRecordsTableOrderingComposer,
          $$SavedRecordsTableAnnotationComposer,
          $$SavedRecordsTableCreateCompanionBuilder,
          $$SavedRecordsTableUpdateCompanionBuilder,
          (SavedRecord, BaseReferences<_$Store, $SavedRecordsTable, SavedRecord>),
          SavedRecord,
          PrefetchHooks Function()
        > {
  $$SavedRecordsTableTableManager(_$Store db, $SavedRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SavedRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SavedRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SavedRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> tab = const Value.absent(),
                Value<String> data = const Value.absent(),
                Value<int> at = const Value.absent(),
                Value<String> by = const Value.absent(),
                Value<bool> removed = const Value.absent(),
                Value<bool> sent = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SavedRecordsCompanion(
                id: id,
                tab: tab,
                data: data,
                at: at,
                by: by,
                removed: removed,
                sent: sent,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String tab,
                required String data,
                required int at,
                required String by,
                required bool removed,
                required bool sent,
                Value<int> rowid = const Value.absent(),
              }) => SavedRecordsCompanion.insert(
                id: id,
                tab: tab,
                data: data,
                at: at,
                by: by,
                removed: removed,
                sent: sent,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SavedRecordsTable, SavedRecord>(table),
                  BaseReferences<_$Store, $SavedRecordsTable, SavedRecord>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SavedRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$Store,
      $SavedRecordsTable,
      SavedRecord,
      $$SavedRecordsTableFilterComposer,
      $$SavedRecordsTableOrderingComposer,
      $$SavedRecordsTableAnnotationComposer,
      $$SavedRecordsTableCreateCompanionBuilder,
      $$SavedRecordsTableUpdateCompanionBuilder,
      (SavedRecord, BaseReferences<_$Store, $SavedRecordsTable, SavedRecord>),
      SavedRecord,
      PrefetchHooks Function()
    >;
typedef $$SettingsTableCreateCompanionBuilder = SettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$SettingsTableUpdateCompanionBuilder = SettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$SettingsTableFilterComposer extends Composer<_$Store, $SettingsTable> {
  $$SettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnFilters(column));
}

class $$SettingsTableOrderingComposer extends Composer<_$Store, $SettingsTable> {
  $$SettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => ColumnOrderings(column));
}

class $$SettingsTableAnnotationComposer extends Composer<_$Store, $SettingsTable> {
  $$SettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$SettingsTableTableManager
    extends
        RootTableManager<
          _$Store,
          $SettingsTable,
          Setting,
          $$SettingsTableFilterComposer,
          $$SettingsTableOrderingComposer,
          $$SettingsTableAnnotationComposer,
          $$SettingsTableCreateCompanionBuilder,
          $$SettingsTableUpdateCompanionBuilder,
          (Setting, BaseReferences<_$Store, $SettingsTable, Setting>),
          Setting,
          PrefetchHooks Function()
        > {
  $$SettingsTableTableManager(_$Store db, $SettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () => $$SettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () => $$SettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback: ({
            required String key,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) => SettingsCompanion.insert(key: key, value: value, rowid: rowid),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SettingsTable, Setting>(table),
                  BaseReferences<_$Store, $SettingsTable, Setting>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$Store,
      $SettingsTable,
      Setting,
      $$SettingsTableFilterComposer,
      $$SettingsTableOrderingComposer,
      $$SettingsTableAnnotationComposer,
      $$SettingsTableCreateCompanionBuilder,
      $$SettingsTableUpdateCompanionBuilder,
      (Setting, BaseReferences<_$Store, $SettingsTable, Setting>),
      Setting,
      PrefetchHooks Function()
    >;

class $StoreManager {
  final _$Store _db;
  $StoreManager(this._db);
  $$SavedRecordsTableTableManager get savedRecords =>
      $$SavedRecordsTableTableManager(_db, _db.savedRecords);
  $$SettingsTableTableManager get settings => $$SettingsTableTableManager(_db, _db.settings);
}
