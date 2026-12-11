import '../core/database/category_local_source.dart';
import '../core/network/dio_client.dart';
import '../models/local_category.dart';
import '../services/sync_service.dart';

/// مستودع الأقسام بنمط Offline-First:
/// - جميع عمليات القراءة والكتابة والتعديل والحذف تبدأ بالتخزين المحلي أولاً عبر CategoryLocalSource.
/// - المزامنة مع الخادم تتم عبر SyncService على مرحلتين.
class CategoryRepository {
  CategoryRepository({
    required CategoryLocalSource localSource,
    required DioClient dioClient,
    SyncService? syncService,
  })  : _localSource = localSource,
        _syncService = syncService ??
            SyncService(
              localSource: localSource,
              dioClient: dioClient,
            );

  final CategoryLocalSource _localSource;
  final SyncService _syncService;

  int _localSequence = 0;

  String _generateTempLocalId() {
    _localSequence++;
    return 'loc_${DateTime.now().microsecondsSinceEpoch}_$_localSequence';
  }

  /// جلب جميع الأقسام النشطة من التخزين المحلي
  Future<List<LocalCategory>> getLocalCategories() {
    return _localSource.getAllCategories();
  }

  /// جلب العمليات المعلقة من التخزين المحلي
  Future<List<LocalCategory>> getPendingOperations() {
    return _localSource.getPendingOperations();
  }

  /// إنشاء قسم محلياً أولاً بحالة SyncStatus.pendingCreate ومعرف مؤقت
  Future<LocalCategory> createCategory(String name) async {
    final localCategory = LocalCategory(
      localId: _generateTempLocalId(),
      serverId: null,
      name: name.trim(),
      syncStatus: SyncStatus.pendingCreate,
      updatedAt: DateTime.now(),
    );
    await _localSource.upsertCategory(localCategory);
    return localCategory;
  }

  /// تعديل قسم محلياً أولاً:
  /// إذا كان serverId == null يبقى pendingCreate، وإلا يصبح pendingUpdate
  Future<LocalCategory> updateCategory(
    LocalCategory category,
    String newName,
  ) async {
    final nextStatus = category.serverId == null
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;

    final updated = category.copyWith(
      name: newName.trim(),
      syncStatus: nextStatus,
      updatedAt: DateTime.now(),
    );
    await _localSource.upsertCategory(updated);
    return updated;
  }

  /// الحذف من الهاتف فقط (مسح من الكاش المحلي دون المساس بالخادم)
  Future<void> removeFromPhoneOnly(String localId) async {
    await _localSource.deletePermanently(localId);
  }

  /// الحذف النهائي (من الهاتف والخادم):
  /// - إذا كان serverId == null يُحذف نهائياً من المحلي فوراً.
  /// - وإلا يُعلّم كـ pendingDelete ليختفي من الواجهة ويُحذف من الخادم عند المزامنة.
  Future<void> deletePermanentlyFromBoth(LocalCategory category) async {
    if (category.serverId == null) {
      await _localSource.deletePermanently(category.localId);
    } else {
      await _localSource.upsertCategory(
        category.copyWith(
          syncStatus: SyncStatus.pendingDelete,
          updatedAt: DateTime.now(),
        ),
      );
    }
  }

  /// مسح التخزين المحلي بالكامل (يُستخدم مثلاً عند تسجيل الخروج)
  Future<void> clearLocalCache() async {
    await _localSource.clearAll();
  }

  /// عدد العمليات المعلقة بانتظار المزامنة
  Future<int> getPendingCount() async {
    final pending = await _localSource.getPendingOperations();
    return pending.length;
  }

  /// حالة تنفيذ المزامنة الحالية
  bool get isSyncing => _syncService.isSyncing;

  /// تشغيل المزامنة ثنائية المراحل (Push Pending ثم Pull & Merge)
  Future<SyncResult> sync() {
    return _syncService.sync();
  }
}
