import 'package:hive_flutter/hive_flutter.dart';

import '../../models/local_category.dart';
import 'category_local_source.dart';

/// تطبيق محرك Hive (NoSQL) للواجهة CategoryLocalSource.
class HiveCategorySource implements CategoryLocalSource {
  HiveCategorySource({
    String boxName = defaultBoxName,
    String? customInitPath,
  })  : _boxName = boxName,
        _customInitPath = customInitPath;

  static const String defaultBoxName = 'local_categories_box';

  final String _boxName;
  final String? _customInitPath;
  Box<LocalCategory>? _box;

  Box<LocalCategory> get _requireBox {
    final box = _box;
    if (box == null || !box.isOpen) {
      throw StateError('لم يتم تهيئة HiveCategorySource. استدعِ init() أولاً.');
    }
    return box;
  }

  @override
  Future<void> init() async {
    if (_customInitPath != null) {
      Hive.init(_customInitPath);
    } else {
      await Hive.initFlutter();
    }

    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(SyncStatusAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(LocalCategoryAdapter());
    }

    _box = Hive.isBoxOpen(_boxName)
        ? Hive.box<LocalCategory>(_boxName)
        : await Hive.openBox<LocalCategory>(_boxName);
  }

  @override
  Future<List<LocalCategory>> getAllCategories() async {
    final items = _requireBox.values
        .where((c) => c.syncStatus != SyncStatus.pendingDelete)
        .toList();
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  @override
  Future<List<LocalCategory>> getPendingOperations() async {
    final items = _requireBox.values
        .where((c) => c.syncStatus != SyncStatus.synced)
        .toList();
    items.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return items;
  }

  @override
  Future<void> upsertCategory(LocalCategory category) async {
    await _requireBox.put(category.localId, category);
  }

  @override
  Future<void> deletePermanently(String localId) async {
    await _requireBox.delete(localId);
  }

  @override
  Future<void> clearAll() async {
    await _requireBox.clear();
  }
}
