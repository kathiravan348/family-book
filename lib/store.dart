/// The phone's own copy of the family book. It works with no internet.
library;

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'records.dart';
import 'saved.dart';

part 'store.g.dart';

class SavedRecords extends Table {
  TextColumn get id => text()();
  TextColumn get tab => text()();
  TextColumn get data => text()();
  IntColumn get at => integer()();
  TextColumn get by => text()();
  BoolColumn get removed => boolean()();
  BoolColumn get sent => boolean()();
  @override
  Set<Column> get primaryKey => {tab, id};
}

class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [SavedRecords, Settings])
class Store extends _$Store implements Saved {
  Store(super.e);

  static Future<Store> onPhone() async {
    final dir = await getApplicationSupportDirectory();
    return Store(NativeDatabase.createInBackground(File(p.join(dir.path, 'family_book.sqlite'))));
  }

  @override
  int get schemaVersion => 1;

  @override
  Future<List<Rec>> everything() async => [
    for (final r in await select(savedRecords).get())
      if (Tab.values.asNameMap()[r.tab] case final tab?)
        Rec(
          tab,
          r.id,
          (jsonDecode(r.data) as Map).cast<String, Object?>(),
          at: r.at,
          by: r.by,
          removed: r.removed,
          sent: r.sent,
        ),
  ];

  @override
  Future<void> put(Iterable<Rec> recs) => batch(
    (b) => b.insertAllOnConflictUpdate(savedRecords, [
      for (final r in recs)
        SavedRecordsCompanion.insert(
          id: r.id,
          tab: r.tab.name,
          data: jsonEncode(r.v),
          at: r.at,
          by: r.by, //
          removed: r.removed,
          sent: r.sent,
        ),
    ]),
  );

  @override
  Future<Map<String, String>> allSettings() async => {
    for (final s in await select(settings).get()) s.key: s.value,
  };

  @override
  Future<void> set(String key, String value) =>
      into(settings).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));

  @override
  Future<void> clear() => transaction(() async {
    await delete(savedRecords).go();
    await delete(settings).go();
  });
}
