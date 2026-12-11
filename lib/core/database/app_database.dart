import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/local_category.dart';
import 'category_local_source.dart';

part 'app_database.g.dart';

/// تعريف جدول الأقسام في SQLite عبر Drift.
@DataClassName('DriftCategoryRow')
class LocalCategories extends Table {
  TextColumn get localId => text()();
  IntColumn get serverId => integer().nullable()();
  TextColumn get name => text()();
  IntColumn get syncStatus => intEnum<SyncStatus>()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {localId};
}

/// تطبيق محرك Drift (SQLite) للواجهة CategoryLocalSource.
@DriftDatabase(tables: [LocalCategories])
class AppDatabase extends _$AppDatabase implements CategoryLocalSource {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  static LazyDatabase _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'categories_offline.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }

  @override
  Future<void> init() async {
    // التأكد من فتح قاعدة البيانات وتنفيذ الترحيل الأولي
    await customSelect('SELECT 1').get();
  }

  @override
  Future<List<LocalCategory>> getAllCategories() async {
    final rows = await (select(localCategories)
          ..where(
            (tbl) => tbl.syncStatus
                .equals(SyncStatus.pendingDelete.index)
                .not(),
          )
          ..orderBy([
            (tbl) => OrderingTerm(
                  expression: tbl.updatedAt,
                  mode: OrderingMode.desc,
                ),
          ]))
        .get();

    return rows.map(_mapRowToModel).toList();
  }

  @override
  Future<List<LocalCategory>> getPendingOperations() async {
    final rows = await (select(localCategories)
          ..where(
            (tbl) => tbl.syncStatus.equals(SyncStatus.synced.index).not(),
          )
          ..orderBy([
            (tbl) => OrderingTerm(
                  expression: tbl.updatedAt,
                  mode: OrderingMode.asc,
                ),
          ]))
        .get();

    return rows.map(_mapRowToModel).toList();
  }

  @override
  Future<void> upsertCategory(LocalCategory category) async {
    await into(localCategories).insertOnConflictUpdate(
      LocalCategoriesCompanion(
        localId: Value(category.localId),
        serverId: Value(category.serverId),
        name: Value(category.name),
        syncStatus: Value(category.syncStatus),
        updatedAt: Value(category.updatedAt),
      ),
    );
  }

  @override
  Future<void> deletePermanently(String localId) async {
    await (delete(localCategories)
          ..where((tbl) => tbl.localId.equals(localId)))
        .go();
  }

  @override
  Future<void> clearAll() async {
    await delete(localCategories).go();
  }

  LocalCategory _mapRowToModel(DriftCategoryRow row) {
    return LocalCategory(
      localId: row.localId,
      serverId: row.serverId,
      name: row.name,
      syncStatus: row.syncStatus,
      updatedAt: row.updatedAt,
    );
  }
}
