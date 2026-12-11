import '../../models/local_category.dart';

/// الواجهة المجردة لمصدر البيانات المحلي (Strategy Pattern)
/// تتيح التبديل بين Drift (SQLite) و Hive (NoSQL) دون تغيير منطق المزامنة أو الواجهة.
abstract class CategoryLocalSource {
  /// تهيئة قاعدة البيانات أو الصندوق المحلي
  Future<void> init();

  /// إرجاع جميع الأقسام النشطة محلياً (باستثناء المحذوفة مؤقتاً pendingDelete)
  Future<List<LocalCategory>> getAllCategories();

  /// إرجاع العمليات المعلقة فقط (pendingCreate, pendingUpdate, pendingDelete)
  Future<List<LocalCategory>> getPendingOperations();

  /// إدراج أو تحديث قسم محلياً بناءً على localId
  Future<void> upsertCategory(LocalCategory category);

  /// حذف القسم نهائياً من التخزين المحلي
  Future<void> deletePermanently(String localId);

  /// مسح جميع الأقسام المخزنة محلياً
  Future<void> clearAll();
}
