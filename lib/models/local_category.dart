import 'package:hive/hive.dart';

import 'category_model.dart';

part 'local_category.g.dart';

/// حالة مزامنة القسم بين التخزين المحلي والخادم.
@HiveType(typeId: 0)
enum SyncStatus {
  @HiveField(0)
  synced,

  @HiveField(1)
  pendingCreate,

  @HiveField(2)
  pendingUpdate,

  @HiveField(3)
  pendingDelete,
}

/// نموذج القسم المحلي المعتمد في استراتيجية التخزين المزدوج (Drift و Hive).
@HiveType(typeId: 1)
class LocalCategory {
  const LocalCategory({
    required this.localId,
    this.serverId,
    required this.name,
    required this.syncStatus,
    required this.updatedAt,
  });

  /// إنشاء كائن محلي من استجابة الخادم (CategoryModel)
  factory LocalCategory.fromServerModel(CategoryModel server) {
    return LocalCategory(
      localId: 'srv_${server.id}',
      serverId: server.id,
      name: server.name,
      syncStatus: SyncStatus.synced,
      updatedAt: server.createAt ?? DateTime.now(),
    );
  }

  /// المعرف المحلي الفريد (المفتاح الأساسي)
  @HiveField(0)
  final String localId;

  /// معرف القسم في الخادم (يكون null عند الإنشاء Offline قبل المزامنة)
  @HiveField(1)
  final int? serverId;

  /// اسم القسم
  @HiveField(2)
  final String name;

  /// حالة المزامنة الحالية
  @HiveField(3)
  final SyncStatus syncStatus;

  /// تاريخ آخر تعديل محلي أو على الخادم
  @HiveField(4)
  final DateTime updatedAt;

  /// هل هذا العنصر بانتظار المزامنة؟
  bool get isPending => syncStatus != SyncStatus.synced;

  /// تحويل إلى CategoryModel للاستخدام مع واجهات أو طلبات الخادم
  CategoryModel toCategoryModel() {
    return CategoryModel(
      id: serverId ?? 0,
      name: name,
      createAt: updatedAt,
    );
  }

  LocalCategory copyWith({
    String? localId,
    int? serverId,
    bool clearServerId = false,
    String? name,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return LocalCategory(
      localId: localId ?? this.localId,
      serverId: clearServerId ? null : (serverId ?? this.serverId),
      name: name ?? this.name,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
